import '../../../data/models/admin_portal.dart';

/// Page size for moderation lists.
///
/// Kept here (rather than beside the admin console it used to live in) because
/// the user-facing moderation screens in settings are the only remaining
/// consumer now that the console is web-only.
const int kPortalPageSize = 25;

/// One page of a moderation list plus the envelope's real total.
class PortalPage<T> {
  final List<T> items;
  final PortalPagination pagination;

  const PortalPage(this.items, this.pagination);

  int get count => pagination.count;

  int get pageCount {
    final pages = (pagination.count / kPortalPageSize).ceil();
    return pages < 1 ? 1 : pages;
  }
}

/// Normalize a moderation list body into rows.
///
/// Three shapes are all legal and all in production:
///  * the `{success, data, message}` envelope, `data` an array;
///  * a bare DRF cursor page `{next, previous, results}`;
///  * a bare array.
///
/// A shape this has never seen must render as "no rows", never as a crash on a
/// settings screen.
List<Map<String, dynamic>> moderationRows(dynamic body) {
  if (body is List) return body.whereType<Map<String, dynamic>>().toList();
  if (body is Map) {
    final envelope = body['success'] == true && body.containsKey('data');
    final candidate = envelope ? body['data'] : body;
    if (candidate is List) {
      return candidate.whereType<Map<String, dynamic>>().toList();
    }
    if (candidate is Map) {
      for (final key in const ['results', 'items']) {
        final nested = candidate[key];
        if (nested is List) {
          return nested.whereType<Map<String, dynamic>>().toList();
        }
      }
    }
  }
  return [];
}

/// Real total behind a moderation list.
///
/// Cursor pagination carries no `count` at all, so a page reads its total from
/// the page-number shape when there is one and otherwise falls back to the rows
/// in hand.
PortalPagination moderationPagination(dynamic body, int fallbackCount) {
  if (body is! Map) return PortalPagination(count: fallbackCount);
  final envelopePagination = body['pagination'];
  if (envelopePagination is Map<String, dynamic>) {
    return PortalPagination.fromJson(envelopePagination);
  }
  // Some moderation views put the total beside `data` rather than in
  // `pagination`, so a queue can show "240 pending" without paginating.
  final topLevelCount = body['count'];
  if (topLevelCount is int) {
    return PortalPagination(
      count: topLevelCount,
      next: body['next'] as String?,
      previous: body['previous'] as String?,
    );
  }
  final results = body['results'];
  if (results is List) {
    return PortalPagination(
      count: fallbackCount,
      next: body['next'] as String?,
      previous: body['previous'] as String?,
    );
  }
  return PortalPagination.fromJson({
    if (topLevelCount is int) 'count': topLevelCount,
    if (body['next'] is String) 'next': body['next'],
    if (body['previous'] is String) 'previous': body['previous'],
  });
}
