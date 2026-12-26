import 'dart:io';

import 'package:buddy_up_flutter/core/offline/offline_sync.dart';
import 'package:buddy_up_flutter/core/offline/media_store.dart';
import 'package:buddy_up_flutter/core/offline/outbox.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DioException _connectionError() => DioException(
  requestOptions: RequestOptions(path: '/'),
  type: DioExceptionType.connectionError,
);

DioException _badRequest() => DioException(
  requestOptions: RequestOptions(path: '/'),
  response: Response<dynamic>(
    requestOptions: RequestOptions(path: '/'),
    statusCode: 400,
  ),
  type: DioExceptionType.badResponse,
);

void main() {
  late OutboxStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = OutboxStore();
  });

  test('replays in order and clears the queue on success', () async {
    await store.add(
      ownerId: 'u1',
      kind: 'a',
      method: 'POST',
      path: '/first/',
      body: const {'x': 1},
    );
    await store.add(
      ownerId: 'u1',
      kind: 'b',
      method: 'PATCH',
      path: '/second/',
      body: const {'y': 2},
    );
    final calls = <String>[];
    final sync = OfflineSyncService(store, (method, path, body) async {
      calls.add('$method $path $body');
      return {
        'success': true,
        'data': {'id': 'server-1'},
      };
    });

    final report = await sync.flush('u1');

    expect(report.synced, 2);
    expect(report.remaining, 0);
    expect(calls, ['POST /first/ {x: 1}', 'PATCH /second/ {y: 2}']);
    expect(await store.pending('u1'), isEmpty);
  });

  test('keeps the queue and stops at a retryable failure', () async {
    await store.add(ownerId: 'u1', kind: 'a', method: 'POST', path: '/first/');
    await store.add(ownerId: 'u1', kind: 'b', method: 'POST', path: '/second/');
    final sync = OfflineSyncService(store, (method, path, body) async {
      if (path == '/second/') throw _connectionError();
      return {'id': 'ok'};
    });

    final report = await sync.flush('u1');

    expect(report.synced, 1);
    expect(report.remaining, 1);
    final pending = await store.pending('u1');
    expect(pending.single.path, '/second/');
    expect(pending.single.attempts, 1);
    expect(pending.single.lastError, isNotEmpty);
  });

  test('drops a payload rejection so the queue cannot wedge', () async {
    await store.add(ownerId: 'u1', kind: 'a', method: 'POST', path: '/broken/');
    await store.add(ownerId: 'u1', kind: 'b', method: 'POST', path: '/fine/');
    final sync = OfflineSyncService(store, (method, path, body) async {
      if (path == '/broken/') throw _badRequest();
      return {'id': 'ok'};
    });

    final report = await sync.flush('u1');

    expect(report.failed, 1);
    expect(report.synced, 1);
    expect(await store.pending('u1'), isEmpty);
  });

  test('resolves a local placeholder to the server id for later ops', () async {
    await store.add(
      ownerId: 'u1',
      kind: 'routine.create',
      method: 'POST',
      path: '/countdowns/routines/',
      tempId: 'client:new',
    );
    await store.add(
      ownerId: 'u1',
      kind: 'routine.checkin',
      method: 'POST',
      path: '/countdowns/routines/client:new/checkin/',
      body: const {'routine_id': 'client:new'},
    );
    final paths = <String>[];
    final sync = OfflineSyncService(store, (method, path, body) async {
      paths.add(path);
      if (path == '/countdowns/routines/') {
        return {
          'success': true,
          'data': {'id': 'server-42'},
        };
      }
      expect(body['routine_id'], 'server-42');
      return {'id': 'checkin-1'};
    });

    await sync.flush('u1');

    expect(paths, [
      '/countdowns/routines/',
      '/countdowns/routines/server-42/checkin/',
    ]);
    // The mapping is pruned once no queued op references the placeholder.
    expect(await store.idMap(), isEmpty);
  });

  test('a flush already running is shared, not duplicated', () async {
    await store.add(ownerId: 'u1', kind: 'a', method: 'POST', path: '/slow/');
    var calls = 0;
    final sync = OfflineSyncService(store, (method, path, body) async {
      calls += 1;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return {'id': 'ok'};
    });

    await Future.wait([sync.flush('u1'), sync.flush('u1')]);

    expect(calls, 1);
  });
  test(
    'media ops carry the file reference and delete it after upload',
    () async {
      final dir = await Directory.systemTemp.createTemp('offline_media_test');
      final file = File('${dir.path}/photo.jpg')..writeAsStringSync('bytes');
      await store.add(
        ownerId: 'u1',
        kind: 'routine.highlight',
        method: 'POST',
        path: '/countdowns/routines/r1/highlights/',
        body: const {'kind': 'photo', 'client_id': 'c1'},
        clientId: 'c1',
        filePath: file.path,
        filename: 'photo.jpg',
      );
      final sync = OfflineSyncService(store, (method, path, body) async {
        expect(body['_file_paths'], [file.path]);
        expect(body['kind'], 'photo');
        expect(body['client_id'], 'c1');
        return {'id': 'hl-1'};
      }, media: OfflineMediaStore(documentsDirectory: () async => dir));

      final report = await sync.flush('u1');

      expect(report.synced, 1);
      expect(await file.exists(), isFalse);
    },
  );

  test('media files survive a retryable failure', () async {
    final dir = await Directory.systemTemp.createTemp('offline_media_test2');
    final file = File('${dir.path}/clip.mp4')..writeAsStringSync('bytes');
    await store.add(
      ownerId: 'u1',
      kind: 'routine.highlight',
      method: 'POST',
      path: '/countdowns/routines/r1/highlights/',
      filePath: file.path,
    );
    final sync = OfflineSyncService(
      store,
      (method, path, body) async => throw _connectionError(),
      media: OfflineMediaStore(documentsDirectory: () async => dir),
    );

    final report = await sync.flush('u1');

    expect(report.remaining, 1);
    expect(await file.exists(), isTrue);
  });
  test('media store copies a picked file into owned storage', () async {
    final docs = await Directory.systemTemp.createTemp('offline_docs');
    final source = File('${docs.path}/picked photo.jpg')
      ..writeAsStringSync('jpeg-bytes');
    final media = OfflineMediaStore(documentsDirectory: () async => docs);

    final stored = await media.persist(source.path);

    expect(stored, contains('offline_media'));
    expect(stored, endsWith('picked_photo.jpg'));
    expect(await File(stored).readAsString(), 'jpeg-bytes');
  });
  test('an upload op resolves its url into a chained send op', () async {
    final dir = await Directory.systemTemp.createTemp('offline_chain');
    final file = File('${dir.path}/photo.jpg')..writeAsStringSync('bytes');
    await store.add(
      ownerId: 'u1',
      kind: 'message.media_upload',
      method: 'POST',
      path: '/messaging/upload/',
      tempId: 'client:upload-temp-1',
      filePath: file.path,
    );
    await store.add(
      ownerId: 'u1',
      kind: 'message.send',
      method: 'POST',
      path: '/messaging/conversations/c1/messages/',
      body: const {'media_url': 'client:upload-temp-1', 'body': ''},
    );
    final sync = OfflineSyncService(
      store,
      (method, path, body) async {
        if (path == '/messaging/upload/') {
          return {
            'success': true,
            'data': {'url': 'https://cdn.example.com/photo.jpg', 'mime': 'image/jpeg'},
          };
        }
        expect(body['media_url'], 'https://cdn.example.com/photo.jpg');
        return {'id': 'msg-1'};
      },
      media: OfflineMediaStore(documentsDirectory: () async => dir),
    );

    final report = await sync.flush('u1');

    expect(report.synced, 2);
    expect(await file.exists(), isFalse);
  });

}
