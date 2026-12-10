import '../../data/models/verification.dart';

/// A run of identical uploads (same type, created in the same minute),
/// collapsed to its latest upload with the rest kept for expansion.
class DocumentCluster {
  /// The latest upload in the cluster — the one reviewers will use.
  final VerificationDocument latest;

  /// Earlier identical uploads, newest first.
  final List<VerificationDocument> duplicates;

  const DocumentCluster({required this.latest, this.duplicates = const []});

  int get total => 1 + duplicates.length;
  bool get isDuplicate => duplicates.isNotEmpty;
  List<VerificationDocument> get all => [latest, ...duplicates];
}

/// All documents of one type, clustered by identical-upload runs.
class DocumentGroup {
  final String documentType;
  final List<DocumentCluster> clusters;

  const DocumentGroup({required this.documentType, required this.clusters});

  int get count => clusters.fold(0, (sum, c) => sum + c.total);

  String get typeLabel => clusters.isEmpty
      ? documentType.replaceAll('_', ' ')
      : clusters.first.latest.typeLabel;
}

/// Groups [documents] by type, collapsing identical uploads.
///
/// Identical means same `document_type` and same `created_at` minute
/// (e.g. the same ID uploaded eight times in a minute renders once, as
/// "×8 uploads — only the latest is used", expandable to the rest).
/// Documents without a parseable `created_at` never collapse. Group order
/// follows first appearance; clusters and their members are newest first.
List<DocumentGroup> groupDocuments(List<VerificationDocument> documents) {
  String? minuteKey(VerificationDocument doc) {
    final parsed = DateTime.tryParse(doc.createdAt ?? '');
    if (parsed == null) return null;
    final local = parsed.toLocal();
    return '${local.year}-${local.month}-${local.day}-'
        '${local.hour}-${local.minute}';
  }

  final byType = <String, Map<String, List<VerificationDocument>>>{};
  final typeOrder = <String>[];
  for (final doc in documents) {
    final clusters = byType.putIfAbsent(doc.documentType, () {
      typeOrder.add(doc.documentType);
      return {};
    });
    final key = minuteKey(doc) ?? 'doc-${doc.id}';
    clusters.putIfAbsent(key, () => []).add(doc);
  }

  DateTime createdOf(VerificationDocument doc) =>
      DateTime.tryParse(doc.createdAt ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  return [
    for (final type in typeOrder)
      DocumentGroup(
        documentType: type,
        clusters: [
          for (final members in byType[type]!.values)
            () {
              final sorted = [...members]
                ..sort((a, b) => createdOf(b).compareTo(createdOf(a)));
              return DocumentCluster(
                latest: sorted.first,
                duplicates: sorted.skip(1).toList(),
              );
            }(),
        ]..sort((a, b) => createdOf(b.latest).compareTo(createdOf(a.latest))),
      ),
  ];
}

/// Whole days until [doc] expires, or null when no `expires_at` is present
/// or it cannot be parsed. Negative means already expired.
int? daysUntilExpiry(VerificationDocument doc, DateTime now) {
  final expires = DateTime.tryParse(doc.expiresAt ?? '');
  if (expires == null) return null;
  final expiryDay = DateTime(expires.year, expires.month, expires.day);
  final today = DateTime(now.year, now.month, now.day);
  return expiryDay.difference(today).inDays;
}
