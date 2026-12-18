import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/marketplace.dart';
import 'marketplace_provider.dart';

/// Every marketplace/professional application the caller has, from
/// `GET /marketplace/my-applications/`.
///
/// Unlike the ownership probes in `business_roles_provider`, a failure here is
/// surfaced rather than swallowed: this is the Applications screen's only data
/// source, and an empty list would read as "you have no applications" when the
/// honest answer is "we could not load them".
final myApplicationsProvider = FutureProvider<List<MyApplication>>((ref) async {
  final repo = ref.watch(marketplaceRepositoryProvider);
  final raw = await repo.getMyApplications();
  final data = raw is Map ? raw['data'] : raw;
  if (data is! List) return const <MyApplication>[];
  return data
      .whereType<Map<String, dynamic>>()
      .map(MyApplication.fromJson)
      .toList();
});

/// Whether an event-organiser application has been approved.
///
/// The single signal behind both the "create event" button and the Events
/// portal, so the two can never disagree.
final hasApprovedOrganiserApplicationProvider = Provider<bool>((ref) {
  final apps = ref.watch(myApplicationsProvider).value;
  if (apps == null) return false;
  return apps.any((app) => app.kind == 'event_organiser' && app.status == 'approved');
});
