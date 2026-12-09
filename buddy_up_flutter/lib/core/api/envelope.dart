import 'package:dio/dio.dart';

/// Helpers for the backend's `{success, data, message, pagination}` envelope
/// (see `api_error.dart` for the error side).
///
/// Older endpoints return bare bodies (a list, or a DRF `{results}` page),
/// newer ones wrap payloads in `data`. These helpers accept both, unwrapping
/// `data` at most twice — the routines parser's long-standing behaviour —
/// so a double-wrapped response can never silently become an empty screen.

/// Unwraps envelope `data` keys (twice) from [raw].
///
/// Accepts a Dio [Response] as well as a decoded body. A map without a
/// `data` key is returned unchanged, as is a bare list/scalar.
dynamic unwrapData(dynamic raw) {
  dynamic value = raw;
  if (value is Response) value = value.data;
  for (var i = 0; i < 2; i++) {
    if (value is Map && value.containsKey('data') && value['data'] != null) {
      value = value['data'];
      continue;
    }
    break;
  }
  return value;
}

/// Raw items of a list payload under [raw]: the unwrapped value when it is a
/// list, otherwise the first of `results`/`items`/`list`/`records`/
/// `routines`/`posts`/`data` present on the unwrapped map.
///
/// Unlike [dataList] this keeps non-map rows so callers can count skipped
/// malformed entries instead of silently losing them.
List<dynamic> dataItems(dynamic raw) {
  final value = unwrapData(raw);
  if (value is List) return value;
  if (value is Map) {
    for (final key in const [
      'results',
      'items',
      'list',
      'records',
      'routines',
      'posts',
      'data',
    ]) {
      final candidate = value[key];
      if (candidate is List) return candidate;
    }
  }
  return const [];
}

/// Map rows of a list payload under [raw] (see [dataItems]).
List<Map<String, dynamic>> dataList(dynamic raw) {
  return [
    for (final item in dataItems(raw))
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

/// The payload under [raw] as a map, or null when it is not one.
Map<String, dynamic>? dataMap(dynamic raw) {
  final value = unwrapData(raw);
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

/// The `pagination` block of an envelope payload, if present.
Map<String, dynamic>? envelopePagination(dynamic raw) {
  dynamic value = raw is Response ? raw.data : raw;
  if (value is Map && value['pagination'] is Map) {
    return Map<String, dynamic>.from(value['pagination'] as Map);
  }
  // Double-wrapped envelopes keep pagination on the outer map; if the outer
  // lookup missed, look one level in as well.
  final inner = unwrapData(raw);
  if (inner is Map && inner['pagination'] is Map) {
    return Map<String, dynamic>.from(inner['pagination'] as Map);
  }
  return null;
}

/// True when the envelope's pagination says another page exists
/// (`has_next`, or a non-null DRF `next` cursor).
bool hasNextPage(dynamic raw) {
  final pagination = envelopePagination(raw);
  if (pagination == null) return false;
  final hasNext = pagination['has_next'];
  if (hasNext is bool) return hasNext;
  return pagination['next'] != null;
}
