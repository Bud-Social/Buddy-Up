import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/envelope.dart';
import '../../shared/navigation/main_header.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/page_loader.dart';

final togetherApiClientProvider = Provider<ApiClient>((_) => ApiClient());

class TogetherPing {
  final String id;
  final String fromUsername;
  final String fromDisplayName;
  final String toUsername;
  final String toDisplayName;
  final String message;
  final String targetType;
  final String targetId;
  final DateTime? scheduledAt;
  final String replyStatus;
  final String replyMessage;
  final DateTime? createdAt;

  const TogetherPing({
    required this.id,
    required this.fromUsername,
    required this.fromDisplayName,
    required this.toUsername,
    required this.toDisplayName,
    required this.message,
    required this.targetType,
    required this.targetId,
    this.scheduledAt,
    required this.replyStatus,
    required this.replyMessage,
    this.createdAt,
  });

  bool get isPending => replyStatus.isEmpty;

  String get targetLabel => switch (targetType) {
    'routine' => 'Routine',
    'countdown' => 'Countdown',
    'activity' => 'Activity',
    'workout' => 'Workout',
    'programme' => 'Programme',
    'session' => 'Session',
    _ => 'Buddy ping',
  };

  factory TogetherPing.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> user(String key) {
      final value = json[key];
      return value is Map
          ? Map<String, dynamic>.from(value)
          : const <String, dynamic>{};
    }

    final from = user('from_user');
    final to = user('to_user');
    return TogetherPing(
      id: '${json['id'] ?? ''}',
      fromUsername: '${from['username'] ?? ''}',
      fromDisplayName: '${from['display_name'] ?? from['username'] ?? ''}',
      toUsername: '${to['username'] ?? ''}',
      toDisplayName: '${to['display_name'] ?? to['username'] ?? ''}',
      message: '${json['message'] ?? ''}',
      targetType: '${json['target_type'] ?? ''}',
      targetId: '${json['target_id'] ?? ''}',
      scheduledAt: DateTime.tryParse('${json['scheduled_at'] ?? ''}'),
      replyStatus: '${json['reply_status'] ?? ''}',
      replyMessage: '${json['reply_message'] ?? ''}',
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }
}

class TogetherState {
  final List<TogetherPing> received;
  final List<TogetherPing> sent;
  final bool isLoading;
  final String? error;

  const TogetherState({
    this.received = const [],
    this.sent = const [],
    this.isLoading = false,
    this.error,
  });

  TogetherState copyWith({
    List<TogetherPing>? received,
    List<TogetherPing>? sent,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return TogetherState(
      received: received ?? this.received,
      sent: sent ?? this.sent,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TogetherNotifier extends Notifier<TogetherState> {
  @override
  TogetherState build() => const TogetherState();

  Dio get _dio => ref.read(togetherApiClientProvider).dio;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final receivedRaw = await _dio.get(
        '/profiles/me/pings/',
        queryParameters: {'direction': 'received', 'limit': 50},
      );
      final sentRaw = await _dio.get(
        '/profiles/me/pings/',
        queryParameters: {'direction': 'sent', 'limit': 50},
      );
      state = state.copyWith(
        received: dataList(
          receivedRaw.data,
        ).map(TogetherPing.fromJson).toList(),
        sent: dataList(sentRaw.data).map(TogetherPing.fromJson).toList(),
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load your pings.'),
      );
    }
  }

  Future<bool> respond(
    String pingId,
    String status, {
    String message = '',
  }) async {
    try {
      await _dio.post(
        '/profiles/pings/$pingId/respond/',
        data: {
          'status': status,
          if (message.trim().isNotEmpty) 'message': message.trim(),
        },
      );
      await load();
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not reply to that ping.'),
      );
      return false;
    }
  }
}

final togetherProvider = NotifierProvider<TogetherNotifier, TogetherState>(
  TogetherNotifier.new,
);

/// Buddy pings inbox/outbox: received invites you can reply to (In / Done /
/// Later / Can't) and sent pings with their reply status. This is where
/// accountability_ping notifications land.
class TogetherScreen extends ConsumerStatefulWidget {
  final String? initialPingId;

  const TogetherScreen({super.key, this.initialPingId});

  @override
  ConsumerState<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends ConsumerState<TogetherScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  bool _openedInitial = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(togetherProvider.notifier).load());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _reply(TogetherPing ping) async {
    final noteController = TextEditingController();
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Reply to @${ping.fromUsername}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(ping.message),
            const SizedBox(height: 16),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in const [
                  ('accepted', 'I\'m in'),
                  ('done', 'Done'),
                  ('later', 'Later'),
                  ('declined', 'Can\'t today'),
                ])
                  FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(option.$1),
                    child: Text(option.$2),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    final note = noteController.text;
    noteController.dispose();
    if (choice == null || !mounted) return;
    final ok = await ref
        .read(togetherProvider.notifier)
        .respond(ping.id, choice, message: note);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Reply sent to @${ping.fromUsername}.'
              : 'Could not send that reply.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(togetherProvider);
    if (widget.initialPingId != null && !_openedInitial && !state.isLoading) {
      final match = state.received.where(
        (p) => p.id == widget.initialPingId && p.isPending,
      );
      if (match.isNotEmpty) {
        _openedInitial = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reply(match.first);
        });
      }
    }
    return Scaffold(
      appBar: MainAppBar(
        title: 'Together',
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Received'),
            Tab(text: 'Sent'),
          ],
        ),
      ),
      body: state.isLoading && state.received.isEmpty && state.sent.isEmpty
          ? const PageLoader()
          : state.error != null && state.received.isEmpty && state.sent.isEmpty
          ? ErrorView(
              message: state.error!,
              onRetry: () => ref.read(togetherProvider.notifier).load(),
            )
          : TabBarView(
              controller: _tabs,
              children: [
                _pingList(state.received, received: true),
                _pingList(state.sent, received: false),
              ],
            ),
    );
  }

  Widget _pingList(List<TogetherPing> pings, {required bool received}) {
    if (pings.isEmpty) {
      return EmptyState(
        icon: Icons.bolt_outlined,
        title: received ? 'No pings yet' : 'Nothing sent yet',
        subtitle: received
            ? 'When a buddy pings you to train together, replies land here.'
            : 'Ping a buddy from a routine, countdown or activity.',
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(togetherProvider.notifier).load(),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: pings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _pingCard(pings[i], received: received),
      ),
    );
  }

  Widget _pingCard(TogetherPing ping, {required bool received}) {
    final cs = Theme.of(context).colorScheme;
    final other = received ? ping.fromDisplayName : ping.toDisplayName;
    final otherHandle = received ? ping.fromUsername : ping.toUsername;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Text(other.isEmpty ? '?' : other[0].toUpperCase()),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$other @$otherHandle',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        ping.targetLabel,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!ping.isPending)
                  Chip(label: Text(_replyLabel(ping.replyStatus)))
                else if (received)
                  const Chip(label: Text('Waiting')),
              ],
            ),
            const SizedBox(height: 8),
            Text(ping.message),
            if (ping.replyMessage.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Reply: ${ping.replyMessage}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ],
            if (received && ping.isPending) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _reply(ping),
                icon: const Icon(Icons.reply, size: 16),
                label: const Text('Reply'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _replyLabel(String status) => switch (status) {
    'accepted' => "I'm in",
    'done' => 'Done',
    'later' => 'Later',
    'declined' => "Can't today",
    _ => status,
  };
}
