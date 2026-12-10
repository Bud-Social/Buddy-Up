import 'package:dio/dio.dart';

import '../../../core/api/envelope.dart';
import '../../../core/utils/constants.dart';
import '../../../data/models/live.dart';

/// Parses any live-list payload shape (envelope `{data: [...]}` incl.
/// double-wrapped, DRF `{results}`, or a bare list). Malformed rows are
/// skipped instead of blanking the whole list.
///
/// Kept in a leaf module (no provider/api-client imports) so widgets and
/// tests can use it without dragging the whole app router graph along.
List<BuddyLive> parseLiveList(dynamic raw) {
  final lives = <BuddyLive>[];
  for (final row in dataList(raw)) {
    try {
      lives.add(BuddyLive.fromJson(row));
    } catch (_) {
      continue;
    }
  }
  return lives;
}

/// Test-facing alias for [parseLiveList].
List<BuddyLive> parseLiveListForTest(dynamic raw) => parseLiveList(raw);

BuddyLive parseLiveDetail(dynamic raw) {
  final map = dataMap(raw);
  if (map == null) throw const FormatException('Live detail payload missing');
  return BuddyLive.fromJson(map);
}

/// Test-facing alias for [parseLiveDetail].
BuddyLive parseLiveDetailForTest(dynamic raw) => parseLiveDetail(raw);

/// A saved replay whose URL has not been published yet (Mux processing).
/// While true the card shows a processing chip and its tap stays disabled;
/// the browser notifier polls the detail endpoint until the URL lands.
bool isReplayProcessing(BuddyLive live) =>
    live.status == 'ended' && live.replaySaved && live.replayUrl.isEmpty;

/// Human label for a wire category value (`nutrition_talk` → `Nutrition talk`).
String liveCategoryLabel(String value) {
  final pretty = value.replaceAll('_', ' ');
  if (pretty.isEmpty) return pretty;
  return pretty[0].toUpperCase() + pretty.substring(1);
}

/// The offline fallback category list (mirrors the `liveCategories` consts).
List<LiveCategory> fallbackLiveCategories() => [
  for (final v in liveCategories)
    LiveCategory(value: v, label: liveCategoryLabel(v)),
];

/// Parses `GET /lives/categories/` → `{data: [{value,label,icon,color}]}`.
/// Bare string rows are accepted too (older/fake payloads). Rows without a
/// value are skipped; callers fall back to [fallbackLiveCategories] when
/// the result is empty.
List<LiveCategory> parseLiveCategories(dynamic raw) {
  final categories = <LiveCategory>[];
  for (final row in dataItems(raw)) {
    try {
      if (row is String) {
        if (row.isEmpty) continue;
        categories.add(LiveCategory(value: row, label: liveCategoryLabel(row)));
        continue;
      }
      if (row is! Map) continue;
      final category = LiveCategory.fromJson(Map<String, dynamic>.from(row));
      if (category.value.isEmpty) continue;
      categories.add(
        category.label.isEmpty
            ? category.copyWith(label: liveCategoryLabel(category.value))
            : category,
      );
    } catch (_) {
      continue;
    }
  }
  return categories;
}

/// Test-facing alias for [parseLiveCategories].
List<LiveCategory> parseLiveCategoriesForTest(dynamic raw) =>
    parseLiveCategories(raw);

/// Existing-live identity carried by a start-live 409 payload:
/// `{data: {live: {id, title}}}` (coordinator contract), with older
/// `{data: {live_id}}` / `{live: {id}}` shapes still accepted.
({String? id, String? title}) existingLiveFromStartError(Object? error) {
  dynamic body;
  if (error is DioException) body = error.response?.data;
  if (error is Map) body = error;
  final candidates = <dynamic>[body];
  if (body is Map) {
    candidates.add(body['data']);
    candidates.add(body['live']);
    if (body['data'] is Map) {
      candidates.add((body['data'] as Map)['live']);
    }
  }
  String? id;
  String? title;
  for (final candidate in candidates) {
    if (candidate is! Map) continue;
    id ??= candidate['live_id']?.toString();
    final rawId = id ?? candidate['id']?.toString();
    if (rawId != null && rawId.isNotEmpty) id = rawId;
    final rawTitle = candidate['title']?.toString();
    if (rawTitle != null && rawTitle.isNotEmpty) title ??= rawTitle;
  }
  return (id: (id != null && id.isNotEmpty) ? id : null, title: title);
}

/// Pulls a live id out of a start-live conflict payload, when the server
/// carries one: `{data: {live_id}}`, `{data: {live: {id}}}`, or a bare
/// `{live_id}` / `{id}` at the top level. Null when absent.
String? liveIdFromStartError(Object? error) {
  dynamic body;
  if (error is DioException) body = error.response?.data;
  if (error is Map) body = error;
  final candidates = <dynamic>[body];
  if (body is Map) {
    candidates.add(body['data']);
    candidates.add(body['live']);
    if (body['data'] is Map) {
      candidates.add((body['data'] as Map)['live']);
    }
  }
  for (final candidate in candidates) {
    if (candidate is! Map) continue;
    for (final key in const ['live_id', 'id']) {
      final value = candidate[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
  }
  return null;
}

/// Friendly viewer-facing wording for a failed live join. Server envelope
/// wording wins via the caller's apiErrorMessage fallback chain; status
/// codes with a well-known meaning get plain sentences instead of codes.
String friendlyLiveJoinMessage(Object? error) {
  int? code;
  if (error is DioException) code = error.response?.statusCode;
  return switch (code) {
    403 => 'You do not have access to this live.',
    404 => 'This live is no longer available.',
    409 => 'This live has already ended.',
    _ => 'Could not join this live.',
  };
}

/// Display chip for an ended live's watermark render: `Watermark processing`
/// while rendering, `Watermark ready` once the watermarked URL is usable.
/// Null when no watermark was ever requested.
String? watermarkChipLabel(BuddyLive live) {
  if (live.watermarkedReplayUrl.isNotEmpty) return 'Watermark ready';
  switch (live.watermarkStatus.trim().toLowerCase()) {
    case 'processing':
    case 'pending':
    case 'requested':
    case 'queued':
      return 'Watermark processing';
    case 'ready':
      return 'Watermark ready';
    case 'failed':
      return 'Watermark failed';
    default:
      return null;
  }
}
