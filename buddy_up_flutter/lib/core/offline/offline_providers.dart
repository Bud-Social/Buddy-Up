import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'local_notes.dart';
import 'log_sync.dart';
import 'media_store.dart';
import 'offline_sync.dart';
import 'outbox.dart';

/// Durable mutation queue shared by every feature that writes offline.
final outboxStoreProvider = Provider<OutboxStore>((_) => OutboxStore());

/// On-device store for notes the user keeps off the server.
final localNotesStoreProvider = Provider<LocalNotesStore>(
  (_) => LocalNotesStore(),
);

/// Copies picked media into app-owned storage for offline uploads.
final offlineMediaStoreProvider = Provider<OfflineMediaStore>(
  (_) => OfflineMediaStore(),
);

/// On-device media logs (offline-only entries + hybrid retained copies).
final localMediaLogStoreProvider = Provider<LocalMediaLogStore>(
  (_) => LocalMediaLogStore(),
);

/// Queues multipart media uploads (highlights, day-log media) durably.
final mediaOutboxQueuerProvider = Provider<MediaOutboxQueuer>((ref) {
  return MediaOutboxQueuer(
    ref.watch(outboxStoreProvider),
    ref.watch(offlineMediaStoreProvider),
    logStore: ref.watch(localMediaLogStoreProvider),
  );
});

/// Replays the outbox through the app's shared Dio client.
///
/// An op carrying `_file_path` is sent as multipart form data: the file plus
/// every remaining body entry as a scalar field.
final offlineSyncServiceProvider = Provider<OfflineSyncService>((ref) {
  final store = ref.watch(outboxStoreProvider);
  return OfflineSyncService(store, (method, path, body) async {
    final headers = <String, dynamic>{};
    final rawHeaders = body.remove('_headers');
    if (rawHeaders is Map) {
      headers.addAll(rawHeaders.map((k, v) => MapEntry('$k', v)));
    }
    final fileField = body.remove('_file_field') as String? ?? 'file';
    final forceMultipart = body.remove('_multipart') == true;
    final paths = <String>[
      if (body['_file_path'] is String) body['_file_path'] as String,
      if (body['_file_paths'] is List)
        for (final p in body['_file_paths'] as List) '$p',
    ];
    final Object? data;
    if (paths.isNotEmpty || forceMultipart) {
      final form = FormData();
      for (final entry in body.entries) {
        if (entry.value == null ||
            entry.key == '_file_path' ||
            entry.key == '_file_paths' ||
            entry.key == '_file_name') {
          continue;
        }
        if (entry.value is List) {
          for (final item in entry.value as List) {
            form.fields.add(MapEntry(entry.key, '$item'));
          }
        } else {
          form.fields.add(MapEntry(entry.key, '${entry.value}'));
        }
      }
      for (final filePath in paths) {
        if (!await File(filePath).exists()) {
          throw DioException(
            requestOptions: RequestOptions(path: path),
            type: DioExceptionType.connectionError,
            error: 'Queued media file is missing',
          );
        }
        form.files.add(
          MapEntry(fileField, await MultipartFile.fromFile(filePath)),
        );
      }
      data = form;
    } else {
      data = body.isEmpty ? null : body;
    }
    final response = await ApiClient().dio.request<dynamic>(
      path,
      data: data,
      options: Options(method: method, headers: headers),
    );
    return response.data;
  }, media: ref.watch(offlineMediaStoreProvider));
});

/// Live connectivity, used to flush queues as soon as the device reconnects.
final connectivityProvider = StreamProvider<List<ConnectivityResult>>((ref) {
  return Connectivity().onConnectivityChanged;
});

/// connectivity_plus reports the transport, not reachability: a connected
/// Wi-Fi with no internet still says `wifi`. That is fine here because every
/// flush treats a transport failure as retryable and keeps the queue.
bool hasNetwork(List<ConnectivityResult>? results) {
  if (results == null) {
    return true; // unknown: assume online, let the request decide
  }
  return results.any((result) => result != ConnectivityResult.none);
}

final isOnlineProvider = Provider<bool>((ref) {
  final status = ref.watch(connectivityProvider);
  return hasNetwork(status.value);
});
