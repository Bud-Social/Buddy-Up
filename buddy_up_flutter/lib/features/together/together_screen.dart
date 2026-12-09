import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_provider.dart';
import '../../shared/navigation/main_header.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/page_loader.dart';
import 'together_provider.dart';

export 'together_provider.dart';

const List<(String, String)> _statusOptions = [
  ('accepted', "I'm in"),
  ('done', 'Done'),
  ('later', 'Later'),
  ('declined', "Can't"),
];

String _statusLabel(String status) => switch (status) {
  'accepted' => "I'm in",
  'done' => 'Done',
  'later' => 'Later',
  'declined' => "Can't today",
  _ => status,
};

String _myUsernameFor(WidgetRef ref, TogetherPing ping, {bool? received}) {
  final authName = ref.read(authProvider).profile?.username ?? '';
  if (authName.isNotEmpty) return authName;
  return (received ?? false) ? ping.toUsername : ping.fromUsername;
}

/// Buddy pings inbox/outbox/send, extracted so the Notifications
/// "Pings" tab can embed exactly the same body as the `/together`
/// route. Received invites open a thread; Sent shows thread state;
/// Send pings confirmed buddies.
class TogetherPingsBody extends ConsumerStatefulWidget {
  final String? initialPingId;
  final String? initialTargetType;
  final String? initialTargetId;

  const TogetherPingsBody({
    super.key,
    this.initialPingId,
    this.initialTargetType,
    this.initialTargetId,
  });

  @override
  ConsumerState<TogetherPingsBody> createState() => _TogetherPingsBodyState();
}

class _TogetherPingsBodyState extends ConsumerState<TogetherPingsBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  bool _openedInitial = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(togetherProvider.notifier).load();
      ref.read(togetherProvider.notifier).loadBuddies();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openThread(TogetherPing ping) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TogetherThreadScreen(pingId: ping.id, initialPing: ping),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(togetherProvider);
    if (widget.initialPingId != null && !_openedInitial && !state.isLoading) {
      final match = [
        ...state.received,
        ...state.sent,
      ].where((p) => p.id == widget.initialPingId);
      if (match.isNotEmpty) {
        _openedInitial = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openThread(match.first);
        });
      }
    }

    if (state.isLoading && state.received.isEmpty && state.sent.isEmpty) {
      return const PageLoader();
    }
    if (state.error != null && state.received.isEmpty && state.sent.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: () => ref.read(togetherProvider.notifier).load(),
      );
    }

    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Received'),
            Tab(text: 'Sent'),
            Tab(text: 'Send'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _pingList(state.received, received: true),
              _pingList(state.sent, received: false),
              _TogetherSendTab(
                initialTargetType: widget.initialTargetType,
                initialTargetId: widget.initialTargetId,
              ),
            ],
          ),
        ),
      ],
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
    final otherAvatar = received ? ping.fromAvatarUrl : ping.toAvatarUrl;
    final myUsername = _myUsernameFor(ref, ping, received: received);
    final preview = ping.lastMessage?.body.isNotEmpty == true
        ? ping.lastMessage!.body
        : ping.message;

    final String chipLabel;
    if (ping.threadFull) {
      chipLabel = 'Thread full';
    } else if (ping.canReplyNow(myUsername)) {
      chipLabel = 'Your turn';
    } else if (ping.replyStatus.isNotEmpty) {
      chipLabel = _statusLabel(ping.replyStatus);
    } else {
      chipLabel = received ? 'Waiting for them' : 'Waiting';
    }

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openThread(ping),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundImage: otherAvatar.isNotEmpty
                        ? NetworkImage(otherAvatar)
                        : null,
                    child: otherAvatar.isNotEmpty
                        ? null
                        : Text(other.isEmpty ? '?' : other[0].toUpperCase()),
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
                          '${ping.targetLabel} · ${ping.repliesCount}/$kMaxPingReplies replies',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Chip(label: Text(chipLabel)),
                ],
              ),
              const SizedBox(height: 8),
              Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Text(
                'Tap to open thread',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-page ping thread: alternating bubbles, per-message status
/// chips, turn indicator and a composer that appends via
/// `POST /profiles/pings/{id}/messages/` (the first reply may also
/// carry a status). Disabled at the thread cap.
class TogetherThreadScreen extends ConsumerStatefulWidget {
  final String pingId;
  final TogetherPing? initialPing;

  const TogetherThreadScreen({
    super.key,
    required this.pingId,
    this.initialPing,
  });

  @override
  ConsumerState<TogetherThreadScreen> createState() =>
      _TogetherThreadScreenState();
}

class _TogetherThreadScreenState extends ConsumerState<TogetherThreadScreen> {
  final _controller = TextEditingController();
  String? _status;
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(togetherProvider);
    final ping = state.pingById(widget.pingId) ?? widget.initialPing;
    if (ping == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ping thread')),
        body: const Center(child: Text('Ping not found.')),
      );
    }

    final received = state.received.any((p) => p.id == ping.id);
    final sent = state.sent.any((p) => p.id == ping.id);
    final myUsername = _myUsernameFor(ref, ping, received: received && !sent);
    final other = received && !sent ? ping.fromDisplayName : ping.toDisplayName;
    final otherHandle = received && !sent ? ping.fromUsername : ping.toUsername;
    final canSend =
        ping.canReplyNow(myUsername) && !ping.threadFull && !_sending;
    final isFirstReply = ping.repliesCount == 0;

    return Scaffold(
      appBar: AppBar(title: Text('$other @$otherHandle')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                Chip(
                  label: Text(
                    ping.threadFull
                        ? 'Thread full — start a new ping'
                        : ping.canReplyNow(myUsername)
                        ? 'Your turn'
                        : 'Waiting for them',
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${ping.repliesCount}/$kMaxPingReplies replies · ${ping.targetLabel}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final m in ping.messages)
                  _bubble(
                    m,
                    m.senderUsername == myUsername && myUsername.isNotEmpty,
                  ),
                if (ping.messages.isEmpty)
                  Text(
                    ping.message,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isFirstReply && !ping.threadFull) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in _statusOptions)
                          ChoiceChip(
                            label: Text(option.$2),
                            selected: _status == option.$1,
                            onSelected: (selected) => setState(
                              () => _status = selected ? option.$1 : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          enabled: canSend,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: ping.threadFull
                                ? 'Thread full — start a new ping'
                                : 'Reply…',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.send),
                        tooltip: 'Send',
                        onPressed: canSend && _controller.text.trim().isNotEmpty
                            ? _send
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(TogetherPingMessage m, bool mine) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? cs.primaryContainer : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '@${m.senderUsername}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(m.body),
            if (m.replyStatus.isNotEmpty) ...[
              const SizedBox(height: 6),
              Chip(
                label: Text(_statusLabel(m.replyStatus)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    final ok = await ref
        .read(togetherProvider.notifier)
        .sendThreadMessage(widget.pingId, text, status: _status);
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      setState(() {
        _controller.clear();
        _status = null;
      });
    } else {
      final error = ref.read(togetherProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Could not send that message.')),
      );
    }
  }
}

/// Send tab: confirmed-buddy cards with a Ping button each, optional
/// multi-select, and a search fallback when the buddy list is empty.
class _TogetherSendTab extends ConsumerStatefulWidget {
  final String? initialTargetType;
  final String? initialTargetId;

  const _TogetherSendTab({this.initialTargetType, this.initialTargetId});

  @override
  ConsumerState<_TogetherSendTab> createState() => _TogetherSendTabState();
}

class _TogetherSendTabState extends ConsumerState<_TogetherSendTab> {
  final _searchController = TextEditingController();
  final Set<String> _selected = {};
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      ref.read(togetherProvider.notifier).searchBuddies(value);
    });
  }

  TogetherBuddy _buddyFor(String username, List<TogetherBuddy> pool) {
    for (final b in pool) {
      if (b.username == username) return b;
    }
    return TogetherBuddy(username: username, displayName: username);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(togetherProvider);
    final pool = [...state.buddies, ...state.buddySearchResults];

    Widget buddyCard(TogetherBuddy buddy) {
      final isSelected = _selected.contains(buddy.username);
      final avatarUrl = buddy.avatarUrl ?? '';
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          leading: CircleAvatar(
            backgroundImage: avatarUrl.isNotEmpty
                ? NetworkImage(avatarUrl)
                : null,
            child: avatarUrl.isNotEmpty
                ? null
                : Text(
                    buddy.displayName.isEmpty
                        ? '?'
                        : buddy.displayName[0].toUpperCase(),
                  ),
          ),
          title: Text(buddy.displayName),
          subtitle: Text('@${buddy.username}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected)
                const Icon(Icons.check_circle, color: Colors.green),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: () => showTogetherPingComposer(
                  context,
                  ref,
                  recipients: [buddy],
                  initialTargetType: widget.initialTargetType,
                  initialTargetId: widget.initialTargetId,
                ),
                child: const Text('Ping'),
              ),
            ],
          ),
          onTap: () => setState(() {
            if (isSelected) {
              _selected.remove(buddy.username);
            } else {
              _selected.add(buddy.username);
            }
          }),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search buddies by name or @username',
            border: OutlineInputBorder(),
          ),
          onChanged: _onSearch,
        ),
        if (_selected.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final username in _selected)
                Chip(
                  label: Text('@$username'),
                  onDeleted: () => setState(() => _selected.remove(username)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => showTogetherPingComposer(
              context,
              ref,
              recipients: [for (final u in _selected) _buddyFor(u, pool)],
              initialTargetType: widget.initialTargetType,
              initialTargetId: widget.initialTargetId,
            ),
            child: Text('Ping selected (${_selected.length})'),
          ),
        ],
        const SizedBox(height: 16),
        if (state.buddySearchResults.isNotEmpty) ...[
          Text(
            'Search results',
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final b in state.buddySearchResults) buddyCard(b),
          const SizedBox(height: 8),
        ],
        Text(
          'Your buddies',
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (state.buddies.isEmpty)
          Text(
            'No buddies loaded yet — search above to find one.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          )
        else
          for (final b in state.buddies) buddyCard(b),
      ],
    );
  }
}

List<String> _templatesFor(String targetType) {
  final thing = switch (targetType) {
    'routine' => 'this routine',
    'countdown' => 'this countdown',
    'activity' => 'this activity',
    'workout' => 'this workout',
    'programme' => 'this programme',
    'session' => 'this session',
    _ => 'training together',
  };
  return [
    'Hey — fancy $thing together? 💪',
    "I'm in — let's do $thing together!",
    "Checking in — how's your workout going?",
  ];
}

/// Composer sheet: Automatic templates (3 canned) vs Custom text,
/// with optional target chips preselected from the opening context.
Future<bool?> showTogetherPingComposer(
  BuildContext context,
  WidgetRef ref, {
  required List<TogetherBuddy> recipients,
  String? initialTargetType,
  String? initialTargetId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _PingComposerSheet(
      ref: ref,
      recipients: recipients,
      initialTargetType: initialTargetType,
      initialTargetId: initialTargetId,
    ),
  );
}

class _PingComposerSheet extends StatefulWidget {
  final WidgetRef ref;
  final List<TogetherBuddy> recipients;
  final String? initialTargetType;
  final String? initialTargetId;

  const _PingComposerSheet({
    required this.ref,
    required this.recipients,
    this.initialTargetType,
    this.initialTargetId,
  });

  @override
  State<_PingComposerSheet> createState() => _PingComposerSheetState();
}

class _PingComposerSheetState extends State<_PingComposerSheet> {
  static const _targetOptions = [
    ('general', 'General'),
    ('routine', 'Routine'),
    ('countdown', 'Countdown'),
    ('activity', 'Activity'),
    ('workout', 'Workout'),
    ('programme', 'Programme'),
    ('session', 'Session'),
  ];

  final _customController = TextEditingController();
  String _mode = 'automatic';
  int _template = 0;
  late String _targetType;
  String? _targetId;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTargetType ?? 'general';
    _targetType = _targetOptions.any((o) => o.$1 == initial)
        ? initial
        : 'general';
    _targetId =
        (widget.initialTargetId != null && widget.initialTargetId!.isNotEmpty)
        ? widget.initialTargetId
        : null;
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  String get _message {
    if (_mode == 'automatic') {
      final templates = _templatesFor(_targetType);
      return templates[_template.clamp(0, templates.length - 1)];
    }
    return _customController.text.trim();
  }

  Future<void> _send() async {
    final message = _message;
    if (message.isEmpty || widget.recipients.isEmpty) return;
    setState(() => _sending = true);
    var sent = 0;
    for (final recipient in widget.recipients) {
      final ok = await widget.ref
          .read(togetherProvider.notifier)
          .sendPing(
            toUsername: recipient.username,
            message: message,
            targetType: _targetType == 'general' ? null : _targetType,
            targetId: _targetId,
          );
      if (ok) sent++;
    }
    if (!mounted) return;
    setState(() => _sending = false);
    if (sent > 0) {
      Navigator.of(context).pop(true);
    } else {
      final error = widget.ref.read(togetherProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Could not send that ping.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final templates = _templatesFor(_targetType);
    final targetLabel = _targetOptions
        .firstWhere(
          (o) => o.$1 == _targetType,
          orElse: () => ('general', 'General'),
        )
        .$2;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ping ${widget.recipients.map((r) => '@${r.username}').join(', ')}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'automatic', label: Text('Automatic')),
                ButtonSegment(value: 'custom', label: Text('Custom')),
              ],
              selected: {_mode},
              onSelectionChanged: (value) =>
                  setState(() => _mode = value.first),
            ),
            const SizedBox(height: 12),
            if (_mode == 'automatic')
              for (var i = 0; i < templates.length; i++)
                ListTile(
                  leading: Icon(
                    _template == i
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(templates[i]),
                  onTap: () => setState(() => _template = i),
                )
            else
              TextField(
                controller: _customController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Your message',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            const SizedBox(height: 12),
            Text(
              'For',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in _targetOptions)
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: _targetType == option.$1,
                    onSelected: (_) => setState(() => _targetType = option.$1),
                  ),
              ],
            ),
            if (_targetId != null) ...[
              const SizedBox(height: 8),
              Chip(
                label: Text('$targetLabel · $_targetId'),
                onDeleted: () => setState(() => _targetId = null),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_sending || _message.isEmpty) ? null : _send,
              child: Text(_sending ? 'Sending…' : 'Send ping'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Buddy pings inbox/outbox. This is where accountability_ping
/// notifications land; the full body (including the Send tab) is
/// [TogetherPingsBody].
class TogetherScreen extends ConsumerWidget {
  final String? initialPingId;

  /// Optional preselected ping target (used by the Send composer when
  /// the screen is opened from a routine/countdown/activity).
  final String? initialTargetType;
  final String? initialTargetId;

  const TogetherScreen({
    super.key,
    this.initialPingId,
    this.initialTargetType,
    this.initialTargetId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const MainAppBar(title: 'Together'),
      body: TogetherPingsBody(
        initialPingId: initialPingId,
        initialTargetType: initialTargetType,
        initialTargetId: initialTargetId,
      ),
    );
  }
}
