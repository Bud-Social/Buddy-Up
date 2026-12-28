import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/marketplace.dart';
import '../providers/applications_provider.dart';

/// One place to track every marketplace/professional application.
///
/// The sidebar links here whenever the caller has anything in flight. Each row
/// carries its own status vocabulary from the server, so the screen never has
/// to guess what "under_review" means for a courier versus a shop.
class ApplicationsScreen extends ConsumerWidget {
  const ApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applications = ref.watch(myApplicationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Applications')),
      body: applications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorState(
          message: apiErrorMessage(
            error,
            fallback: 'Could not load your applications.',
          ),
          onRetry: () => ref.invalidate(myApplicationsProvider),
        ),
        data: (rows) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myApplicationsProvider);
            await ref.read(myApplicationsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!rows.any(
                  (app) => app.kind == 'event_organiser' && app.status == 'approved'))
                const _OrganiserPrompt(),
              if (rows.isEmpty)
                const _EmptyState()
              else
                for (final app in rows) _ApplicationCard(application: app),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrganiserPrompt extends StatelessWidget {
  const _OrganiserPrompt();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event_available, color: buddyGreenText(context)),
                const SizedBox(width: 8),
                Text(
                  'Want to run events?',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Event organisers are reviewed separately from shops and gyms. '
              'Apply once, then create events from the Events portal.',
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () =>
                  context.push('/marketplace/events/organiser-application'),
              child: const Text('Apply to organise events'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 12),
      child: Column(
        children: [
          Icon(Icons.assignment_outlined, size: 44, color: cs.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            'No applications yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Applications for shops, courier work, pickup stations, event '
            'organising and professional verification all show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({required this.application});

  final MyApplication application;
  Color _statusColor(ColorScheme cs) => switch (application.status) {
        'approved' => BuddyColors.green,
        'rejected' => cs.error,
        'more_info_needed' => Colors.orange,
        'submitted' || 'under_review' => Colors.blue,
        _ => cs.onSurfaceVariant,
      };

  String get _submittedLabel {
    final parsed = DateTime.tryParse(application.submittedAt ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  void _openPortal(BuildContext context) {
    final route = application.portalRoute;
    if (route == null || route.isEmpty) return;
    context.push(route);
  }

  void _resubmit(BuildContext context) {
    if (application.kind == 'event_organiser') {
      context.push('/marketplace/events/organiser-application');
      return;
    }
    _openPortal(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = _statusColor(cs);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    application.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    application.statusLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            if (_submittedLabel.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Submitted $_submittedLabel',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ],
            if (application.nextStep.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                application.nextStep,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
            if (application.rejectionReason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                application.rejectionReason,
                style: TextStyle(fontSize: 12, color: cs.error, height: 1.4),
              ),
            ],
            if (application.details.isNotEmpty) ...[
              const SizedBox(height: 10),
              ExpansionTile(
                title: const Text('Details'),
                initiallyExpanded: false,
                children: [
                  for (final entry in application.details.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Text('${entry.key}: ${entry.value}'),
                    ),
                ],
              ),
            ],
            if (application.portalAvailable && application.portalRoute != null ||
                application.resubmitAllowed) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  if (application.portalAvailable && application.portalRoute != null)
                    FilledButton.tonal(
                      onPressed: () => _openPortal(context),
                      child: const Text('Open portal'),
                    ),
                  if (application.resubmitAllowed)
                    OutlinedButton(
                      onPressed: () => _resubmit(context),
                      child: const Text('Update & resubmit'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
