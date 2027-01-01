import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../providers/messaging_provider.dart';
import '../providers/livekit_call_provider.dart';
import '../utils/composer_logic.dart';
import '../utils/conversation_identity.dart';
import '../utils/message_identity.dart';
import '../widgets/message_bubble.dart';
import '../widgets/swipe_to_reply.dart';
import '../widgets/typing_indicator.dart';
import '../widgets/reply_preview.dart';
import '../widgets/attachment_menu.dart';
import '../widgets/voice_note_recorder.dart';
import '../widgets/view_once_viewer.dart';
import 'package:dio/dio.dart';
import '../../../data/models/messaging.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/contrast_helper.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/log_sync.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/toast.dart';

import '../../feed/providers/feed_provider.dart' show profileRepositoryProvider;

/// Flat strip above the thread explaining where this chat stands as a buddy
/// relationship. Solid tint only — no gradient, no glow.
class _BuddyBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final Widget? action;

  const _BuddyBanner({
    required this.icon,
    required this.color,
    required this.label,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.1),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _PromoteAction extends StatelessWidget {
  final VoidCallback onPressed;

  const _PromoteAction({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: BuddyColors.green,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: const Text(
        'Ask',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;

  /// Set when opened from Buddy messages. The header then reads the thread as
  /// a discovery chat and can offer "Promote to main chat" — the same action
  /// a thread started from Find a Buddy needs, without duplicating the screen.
  final bool fromBuddyMessages;

  const ChatScreen({
    super.key,
    required this.conversationId,
    this.fromBuddyMessages = false,

    /// Set by the Calls tab's Rejoin pill (the `?call=audio|video` query on
    /// the route) — dials immediately once the screen exists.
    this.autoStartCall,
  });

  final String? autoStartCall;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _imagePicker = ImagePicker();
  Message? _replyToMessage;
  bool _promoting = false;

  /// A picked attachment waiting for send — mirrors the web's pending
  /// preview bar: thumbnail + file name + the 1× toggle + cancel. Nothing
  /// uploads until the user taps send.
  XFile? _pendingMedia;

  /// Search-jump highlight + per-message keys for scroll-to-message.
  String? _highlightedMessageId;
  final Map<String, GlobalKey> _messageKeys = {};
  bool _pendingMediaIsImage = false;
  bool _pendingMediaIsDocument = false;
  bool _viewOncePending = false;

  // Message multi-select (long-press / select mode) for bulk delete/forward.
  final Set<String> _selectedMessageIds = <String>{};
  bool _selectMode = false;
  bool get _isSelectingMessages => _selectMode || _selectedMessageIds.isNotEmpty;

  void _toggleMessageSelect(String id) {
    setState(() {
      _selectMode = true;
      if (!_selectedMessageIds.remove(id)) _selectedMessageIds.add(id);
    });
  }

  void _clearMessageSelection() => setState(() {
        _selectedMessageIds.clear();
        _selectMode = false;
      });

  Future<void> _bulkDeleteSelectedMessages({required bool forEveryone}) async {
    final ids = _selectedMessageIds.toList();
    for (final id in ids) {
      try {
        await ref.read(messagingRepositoryProvider).deleteMessage(id, {'for_everyone': forEveryone});
        ref.read(messagesProvider(widget.conversationId).notifier).removeMessage(id);
      } catch (_) {/* continue */}
    }
    _clearMessageSelection();
  }

  /// Bulk forward: forward every selected message to a chosen conversation.
  Future<void> _bulkForwardSelected() async {
    final ids = _selectedMessageIds.toList();
    if (ids.isEmpty) return;
    // Pick a target conversation (exclude the current one).
    final conversations = ref.read(conversationsProvider).conversations;
    if (conversations.isEmpty) {
      if (mounted) showToast(context, 'No conversations to forward to.', type: ToastType.error);
      return;
    }
    final targetId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forward messages'),
        content: SizedBox(
          width: 320,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final c in conversations)
                if (c.id != widget.conversationId)
                  ListTile(
                    title: Text(c.groupName.isNotEmpty ? c.groupName : (c.participantsData.isNotEmpty ? (c.participantsData.first.displayName.isNotEmpty ? c.participantsData.first.displayName : c.participantsData.first.username) : 'Chat')),
                    subtitle: Text(c.isGroup ? '${c.participantsData.length} members' : 'Direct'),
                    onTap: () => Navigator.of(ctx).pop(c.id),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        ],
      ),
    );
    if (targetId == null) return;
    for (final id in ids) {
      try {
        await ref.read(messagingRepositoryProvider).forwardMessage(id, {'conversation_id': targetId});
      } catch (_) {/* continue */}
    }
    _clearMessageSelection();
    if (mounted) showToast(context, '${ids.length} message${ids.length == 1 ? '' : 's'} forwarded.', type: ToastType.success);
  }

  /// Recorded voice note waiting in the preview bar (play/seek/delete/send).
  /// Set when recorder stops; cleared on send (optimistic bubble takes over)
  /// or delete.
  String? _pendingVoicePath;
  int _pendingVoiceDurationMs = 0;
  bool _voiceViewOncePending = false;

  /// Conversation the header reads when the list provider does not carry this
  /// thread — a Buddy-messages deep link, or a conversation the discovery
  /// filter has not picked up. The provider copy always wins when present, so
  /// this is a fallback, never a cache that shadows fresher data.
  Conversation? _convo;

  StreamSubscription<ChatEvent>? _socketSub;

  /// Re-fetches the thread when a view-once broadcast arrives for a message
  /// that was not in the loaded state (see handleViewOnceOpenedEvent).
  ProviderSubscription<Map<String, int>>? _viewOnceSignalSub;

  /// Both ids that mean "me" (auth user id + profile `user_id`). The old
  /// code compared `senderId` against `user?.id` alone; before the profile
  /// fetch lands that is null and every bubble flipped to the other side.
  Set<String> get _myIds {
    final auth = ref.read(authProvider);
    return myUserIds(
      authUserId: auth.user?.id,
      profileUserId: auth.profile?.userId,
    );
  }

  String? get _myPrimaryId {
    final auth = ref.read(authProvider);
    return primaryMyUserId(
      authUserId: auth.user?.id,
      profileUserId: auth.profile?.userId,
    );
  }

  /// Single send-enabled rule for the composer (text / staged attachment).
  /// The controller listener (see [initState]) rebuilds on programmatic
  /// text changes too — emoji insertion included — so this stays correct
  /// without an `onChanged` fire.
  bool get _canSend => composerCanSend(
    text: _textController.text,
    hasAttachment: _pendingMedia != null,
  );

  Future<void> _renameGroup(Conversation? convo) async {
    if (convo == null || !convo.isGroup) return;
    final controller = TextEditingController(text: convo.groupName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename group'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Group name',
            hintText: 'Up to 100 characters',
          ),
          maxLength: 100,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.isEmpty || newName == convo.groupName) return;
    try {
      final response = await ref
          .read(messagingRepositoryProvider)
          .renameConversation(widget.conversationId, {'group_name': newName});
      final data = response is Map && response['data'] is Map
          ? response['data'] as Map<String, dynamic>
          : null;
      if (data != null) {
        final updated = Conversation.fromJson(data);
        ref.read(conversationsProvider.notifier).updateConversation(updated);
        if (mounted) setState(() => _convo = updated);
      }
      if (mounted) {
        showToast(context, 'Group renamed.', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not rename group.'),
          type: ToastType.error,
        );
      }
    }
  }

  Future<void> _updatePreference(String key, bool value) async {
    try {
      final response = await ref
          .read(messagingRepositoryProvider)
          .updateConversationPreferences(widget.conversationId, {key: value});
      final data = response is Map && response['data'] is Map
          ? response['data'] as Map<String, dynamic>
          : null;
      if (data != null) {
        final updated = Conversation.fromJson(data);
        ref.read(conversationsProvider.notifier).updateConversation(updated);
        if (mounted) setState(() => _convo = updated);
      }
      if (mounted) {
        showToast(
          context,
          value ? 'Conversation updated.' : 'Preference removed.',
          type: ToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not update conversation.'),
          type: ToastType.error,
        );
      }
    }
  }

  Future<void> _confirmBlock(String username) async {
    final block = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Block this user?'),
        content: Text(
          'Block @$username? They will not be able to message you and this '
          'conversation will be hidden from your inbox.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    if (block != true) return;
    try {
      await ref.read(profileRepositoryProvider).blockUser(username);
      await _updatePreference('is_archived', true);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not block user.'),
          type: ToastType.error,
        );
      }
    }
  }

  Future<void> _reportConversation(String username) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Report conversation'),
        children: [
          for (final option in const [
            'spam',
            'harassment',
            'hate_speech',
            'nudity',
            'other',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(option),
              child: Text(option.replaceAll('_', ' ')),
            ),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await ref.read(profileRepositoryProvider).submitModerationReport({
        'target_user': username,
        'reason': reason,
        'description': 'Reported from a conversation in BuddyUp Fit.',
        'content_url': '',
      });
      if (mounted) {
        showToast(
          context,
          'Report submitted. Thank you.',
          type: ToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not submit report.'),
          type: ToastType.error,
        );
      }
    }
  }

  /// Search over the already-loaded messages: tap a result to jump to it
  /// (highlighted) in the thread.
  void _showConversationSearch() {
    final messages = ref.read(messagesProvider(widget.conversationId)).messages;
    final controller = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final cs = Theme.of(sheetCtx).colorScheme;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final q = controller.text.trim().toLowerCase();
            final results = q.isEmpty
                ? const <Message>[]
                : messages
                      .where((m) => m.body.toLowerCase().contains(q))
                      .toList();
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search messages…',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setSheet(() {}),
                  ),
                  const SizedBox(height: 8),
                  if (q.isNotEmpty && results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No messages match “$q”.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final m in results.take(50))
                            ListTile(
                              title: Text(m.body, maxLines: 2),
                              subtitle: Text(
                                m.createdAt.length >= 10
                                    ? m.createdAt.substring(0, 10)
                                    : m.createdAt,
                              ),
                              onTap: () {
                                Navigator.of(sheetCtx).pop();
                                _jumpToMessage(m);
                              },
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  void _jumpToMessage(Message msg) {
    setState(() => _highlightedMessageId = msg.id);
    void ensureVisible() {
      final ctx = _messageKeys[msg.id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          alignment: 0.5,
        );
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messageKeys[msg.id]?.currentContext != null) {
        ensureVisible();
        return;
      }
      // Lazy list hasn't built it yet: approximate the offset (reverse
      // list: index 0 sits at the bottom), then retry once it's built.
      final displayed = ref
          .read(messagesProvider(widget.conversationId))
          .messages
          .reversed
          .toList();
      final idx = displayed.indexWhere((m) => m.id == msg.id);
      if (idx >= 0 && _scrollController.hasClients) {
        _scrollController.jumpTo(idx * 76.0);
        WidgetsBinding.instance.addPostFrameCallback((_) => ensureVisible());
      }
    });
  }

  Future<void> _confirmClearChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear chat?'),
        content: const Text(
          'All messages in this conversation will be hidden for you. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear chat'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final dio = ref.read(apiClientProvider4).dio;
      await dio.delete(
        '/messaging/conversations/${widget.conversationId}/messages/',
      );
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .clearMessagesLocally();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Chat cleared.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not clear chat. Please retry.')),
        );
      }
    }
  }

  void _showConversationMenu(String? username, Conversation? convo) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                convo?.isPinned == true
                    ? Icons.push_pin
                    : Icons.push_pin_outlined,
              ),
              title: Text(
                convo?.isPinned == true
                    ? 'Unpin conversation'
                    : 'Pin conversation',
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _updatePreference('is_pinned', convo?.isPinned != true);
              },
            ),
            ListTile(
              leading: Icon(
                convo?.isMuted == true
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: Text(
                convo?.isMuted == true
                    ? 'Unmute conversation'
                    : 'Mute conversation',
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _updatePreference('is_muted', convo?.isMuted != true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: const Text('Archive conversation'),
              onTap: () {
                Navigator.of(ctx).pop();
                _updatePreference('is_archived', true);
                context.pop();
              },
            ),
            if (convo?.isGroup == true) ...[
              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline),
                title: const Text('Rename group'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _renameGroup(convo);
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Appearance'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showThemePicker();
              },
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Search in conversation'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showConversationSearch();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Clear chat'),
              onTap: () {
                Navigator.of(ctx).pop();
                _confirmClearChat();
              },
            ),
            if (username != null && username.isNotEmpty) ...[
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text('View profile @$username'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push('/$username');
                },
              ),
              ListTile(
                leading: const Icon(Icons.block_outlined),
                title: Text('Block @$username'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _confirmBlock(username);
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report conversation'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _reportConversation(username);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Chat theme
  Color? _bgColor;
  Color? _senderColor;
  Color? _receiverColor;
  bool _showEmojiPicker = false;

  Color? _parseHexColor(dynamic value) {
    final s = value?.toString() ?? '';
    if (s.isEmpty) return null;
    final hex = s.replaceFirst('#', '');
    if (hex.length != 6 && hex.length != 8) return null;
    return Color(int.parse(hex.length == 6 ? 'ff$hex' : hex, radix: 16));
  }

  String? _colorToHex(Color? c) {
    if (c == null) return null;
    final argb = c.toARGB32().toRadixString(16).padLeft(8, '0');
    return '#${argb.substring(2)}';
  }

  Map<String, dynamic> _readThemeMap(Map<String, dynamic> source) {
    return {
      'background': source['background'] ?? '',
      'senderBubbleColor': source['senderBubbleColor'] ?? '',
      'receiverBubbleColor': source['receiverBubbleColor'] ?? '',
    };
  }

  void _applyThemeFromMap(Map<String, dynamic> map) {
    _bgColor = _parseHexColor(map['background']);
    _senderColor = _parseHexColor(map['senderBubbleColor']);
    _receiverColor = _parseHexColor(map['receiverBubbleColor']);
  }

  void _loadTheme() {
    SharedPreferences.getInstance().then((prefs) {
      final raw = prefs.getString('chat_preferences');
      if (raw == null) return;
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final per = map['perConversationThemes'];
        Map<String, dynamic>? convTheme;
        if (per is Map) {
          final rawConv = per[widget.conversationId];
          if (rawConv is Map) {
            convTheme = Map<String, dynamic>.from(rawConv);
          }
        }
        final effective = convTheme ?? _readThemeMap(map);
        if (!mounted) return;
        setState(() => _applyThemeFromMap(effective));
      } catch (_) {}
    });
  }

  Future<void> _persistConversationTheme(
    Color? bg,
    Color? sender,
    Color? receiver,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('chat_preferences');
    Map<String, dynamic> root = <String, dynamic>{};
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) root = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    final perRaw = root['perConversationThemes'];
    final per = perRaw is Map
        ? Map<String, dynamic>.from(perRaw)
        : <String, dynamic>{};
    final isDefault = bg == null && sender == null && receiver == null;
    if (isDefault) {
      per.remove(widget.conversationId);
    } else {
      per[widget.conversationId] = {
        'background': _colorToHex(bg) ?? '',
        'senderBubbleColor': _colorToHex(sender) ?? '',
        'receiverBubbleColor': _colorToHex(receiver) ?? '',
      };
    }
    root['perConversationThemes'] = per;
    await prefs.setString('chat_preferences', jsonEncode(root));
  }

  @override
  void initState() {
    super.initState();
    _loadTheme();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(messagesProvider(widget.conversationId).notifier).loadMessages();
      _ensureConversation();
      _connectSocket();
      _viewOnceSignalSub = ref.listenManual<Map<String, int>>(
        viewOnceOpenedSignalProvider,
        (prev, next) {
          if (next[widget.conversationId] != prev?[widget.conversationId]) {
            ref
                .read(messagesProvider(widget.conversationId).notifier)
                .loadMessages();
          }
        },
      );
      if (widget.autoStartCall != null) {
        // One-shot: the Rejoin pill's deep link. Small delay lets the
        // socket/notification listener wire up before the join dialog-free.
        unawaited(_startCall(widget.autoStartCall!));
      }
    });
    _scrollController.addListener(_onScroll);
    // Rebuild on *every* text change, including programmatic ones (emoji
    // picker inserts, clear()) that never fire TextField.onChanged. Without
    // this the send button stayed in its mic state after inserting an emoji.
    _textController.addListener(_onComposerTextChanged);
  }

  void _onComposerTextChanged() {
    if (mounted) setState(() {});
  }

  void _insertEmoji(String emoji) {
    final text = _textController.text;
    final sel = _textController.selection;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    final next = text.replaceRange(start, end, emoji);
    _textController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _backspaceEmoji() {
    final text = _textController.text;
    final sel = _textController.selection;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    if (start != end) {
      final next = text.replaceRange(start, end, '');
      _textController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: start),
      );
      return;
    }
    if (start <= 0) return;
    final before = text.substring(0, start);
    final after = text.substring(start);
    final chars = before.characters;
    if (chars.isEmpty) return;
    final trimmed = chars.skipLast(1).toString();
    _textController.value = TextEditingValue(
      text: '$trimmed$after',
      selection: TextSelection.collapsed(offset: trimmed.length),
    );
  }

  void _connectSocket() {
    final socket = ref.read(chatSocketProvider(widget.conversationId));
    if (socket == null) return;
    _socketSub?.cancel();
    _socketSub = socket.events.listen((event) {
      event.when(
        message: (data) async {
          final msg = Message.fromJson(data);
          final mine = isMineSenderId(msg.senderId, _myIds);
          await ref
              .read(messagesProvider(widget.conversationId).notifier)
              .addMessageDecrypted(msg);
          if (!mine) {
            HapticFeedback.lightImpact();
            SystemSound.play(SystemSoundType.click);
          }
          _scrollToBottom();
        },
        typingStart: (userId, username, displayName, avatarUrl) {
          ref
              .read(messagesProvider(widget.conversationId).notifier)
              .setTyping(
                true,
                displayName.isNotEmpty ? displayName : username,
                avatarUrl: avatarUrl.isNotEmpty ? avatarUrl : null,
              );
        },
        typingStop: (userId, username) {
          ref
              .read(messagesProvider(widget.conversationId).notifier)
              .setTyping(false, null);
        },
        read: (conversationId, readerId, messageId, count) {
          if (!isMineSenderId(readerId, _myIds)) {
            ref
                .read(messagesProvider(widget.conversationId).notifier)
                .setRead(readerId);
          }
        },
        react: (conversationId, messageId, reactions) {
          ref
              .read(messagesProvider(widget.conversationId).notifier)
              .updateMessage(messageId, reactions);
        },
        callSignal: (_, _, _) {},
      );
    });
  }

  /// The header needs the conversation itself — its title, participants and
  /// promotion state all live on it. A deep link (or a Buddy-messages thread
  /// the filtered list does not carry yet) arrives with nothing in the
  /// provider, so pull the single record rather than showing a bare "Chat".
  Future<void> _ensureConversation({bool force = false}) async {
    final known = ref
        .read(conversationsProvider)
        .conversations
        .any((c) => c.id == widget.conversationId);
    if (known && !force) return;
    try {
      final raw = await ref
          .read(messagingRepositoryProvider)
          .getConversation(widget.conversationId);
      final data = raw['data'];
      if (data is! Map<String, dynamic>) return;
      final convo = Conversation.fromJson(data);
      // Publishing to the list keeps a promoted thread in place; keeping a
      // local copy means the header still works when the active filter would
      // have dropped it.
      ref.read(conversationsProvider.notifier).updateConversation(convo);
      if (mounted) setState(() => _convo = convo);
    } catch (_) {
      // A thread we cannot read still shows its messages; only the header
      // falls back to generic text.
    }
  }

  /// Call-log event bubble tapped — the web's "call again" dialog.
  void _showCallAgainDialog(Message msg) {
    final call = (msg.metadata['call'] as Map?)?.cast<String, dynamic>();
    final isVideo = call?['call_type'] == 'video';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: Text(
          'Call again?',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          isVideo
              ? 'Start a video call in this chat?'
              : 'Start a voice call in this chat?',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Not now'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _startCall(isVideo ? 'video' : 'audio');
            },
            icon: Icon(isVideo ? Icons.videocam : Icons.phone),
            label: Text(isVideo ? 'Video' : 'Voice'),
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }

  /// Recipient tapped the view-once pill. Flip the local copy first (the
  /// media URL is still in this in-memory message), fire the endpoint best
  /// effort, then open the fullscreen viewer — after the next fetch the
  /// server withholds the URL and the bubble becomes a tombstone.
  Future<void> _openViewOnce(Message msg) async {
    // Consume first: the server returns the media URL only on the first open.
    dynamic response;
    try {
      response = await ref
          .read(messagingRepositoryProvider)
          .markViewOnceOpened(msg.id);
    } catch (_) {
      response = null;
    }
    final data = response is Map && response['data'] is Map
        ? response['data'] as Map<String, dynamic>
        : null;
    final mediaUrl = (data?['media_url'] as String?)?.isNotEmpty == true
        ? data!['media_url'] as String
        : msg.mediaUrl;
    if (mediaUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Media no longer available')),
        );
      }
      return;
    }
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .markViewOnceOpened(msg.id);
    if (!mounted) return;
    final isAudio =
        (data?['message_type'] as String?) == 'voice' ||
        msg.mediaMime.startsWith('audio/');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ViewOnceViewer(
          mediaUrl: mediaUrl,
          mediaMime: (data?['media_mime'] as String?) ?? msg.mediaMime,
          isAudio: isAudio,
        ),
      ),
    );
  }

  Future<void> _startCall(String callType) async {
    await ref
        .read(liveKitCallProvider.notifier)
        .join(widget.conversationId, callType);
  }

  void _onScroll() {
    if (_scrollController.position.pixels <=
        _scrollController.position.minScrollExtent + 100) {
      ref.read(messagesProvider(widget.conversationId).notifier).loadMore();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _viewOnceSignalSub?.close();
    _socketSub?.cancel();
    _textController.removeListener(_onComposerTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String? _peerUsername() {
    final convo = ref
        .read(conversationsProvider)
        .conversations
        .where((c) => c.id == widget.conversationId)
        .firstOrNull;
    if (convo == null || convo.isGroup) return null;
    final myIds = <String>{
      ref.read(authProvider).user?.id ?? '',
      ref.read(authProvider).profile?.userId ?? '',
    }.where((e) => e.isNotEmpty);
    for (final p in convo.participantsData) {
      if (!myIds.contains(p.userId)) return p.username;
    }
    return null;
  }

  Future<void> _sendMessage() async {
    // A pending attachment sends with the send button, exactly like the web.
    if (_pendingMedia != null) {
      _sendPendingMedia();
      return;
    }
    final body = _textController.text.trim();
    if (body.isEmpty) return;

    final socket = ref.read(chatSocketProvider(widget.conversationId));
    final connected = socket?.isConnected ?? false;
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    final myId = auth.user?.id ?? profile?.userId ?? '';
    final tempId = 'temp-${const Uuid().v4()}';
    final replyTo = _replyToMessage;

    final metadata = <String, dynamic>{
      if (replyTo != null) ...{
        'reply_sender_name': replyTo.senderData.displayName,
        'reply_body': replyTo.body,
      },
      kClientTempIdKey: tempId,
    };
    final payload = <String, dynamic>{
      'body': body,
      'message_type': 'text',
      'media_url': '',
      'media_mime': '',
      'file_name': '',
      'reply_to_id': replyTo?.id,
      'metadata': metadata,
    };

    // Optimistic bubble first: with a clock while it is only queued here.
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .addOptimisticMessage(
          Message(
            id: tempId,
            conversationId: widget.conversationId,
            senderId: myId,
            messageType: 'text',
            body: body,
            replyToId: replyTo?.id,
            metadata: {
              ...metadata,
              kPendingUploadKey: true,
              if (!connected) kQueuedOfflineKey: true,
            },
            senderData: ParticipantData(
              userId: myId,
              username: profile?.username ?? '',
              displayName: profile?.displayName ?? 'You',
              avatarUrl: profile?.avatarUrl ?? '',
            ),
            createdAt: DateTime.now().toUtc().toIso8601String(),
          ),
        );

    _textController.clear();
    setState(() => _replyToMessage = null);
    _scrollToBottom();

    // Device-only mode: keep the message here and never send it.
    final syncMode = await logSyncMode();
    if (syncMode == LogSyncMode.offline) {
      final ownerId = auth.user?.id;
      if (ownerId != null) {
        await ref
            .read(localMediaLogStoreProvider)
            .create(
              ownerId: ownerId,
              targetType: 'chat_message',
              targetId: widget.conversationId,
              kind: 'text',
              filePath: '',
              filename: '',
              clientId: tempId,
              mode: LogSyncMode.offline,
              extra: {'temp_id': tempId, 'body': body},
            );
      }
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .markQueuedOffline(tempId);
      return;
    }

    // E2E: encrypt 1:1 text before it goes out; keep a plaintext mirror so my own
    // bubble/echo shows plaintext (the wire envelope is encrypted to the peer).
    final peerUsername = _peerUsername();
    if (peerUsername != null) {
      final enc = await ref
          .read(e2eServiceProvider)
          .encryptToPeer(body, peerUsername);
      if (enc != null) {
        payload['body'] = enc;
await ref
              .read(messagesProvider(widget.conversationId).notifier)
              .rememberOwnE2E(tempId, body);
      }
    }

    if (connected && socket != null) {
      socket.sendMessagePayload(payload);
      socket.sendTypingStop();
      if (syncMode == LogSyncMode.hybrid && auth.user?.id != null) {
        unawaited(
          ref
              .read(localMediaLogStoreProvider)
              .create(
                ownerId: auth.user!.id,
                targetType: 'chat_message',
                targetId: widget.conversationId,
                kind: 'text',
                filePath: '',
                filename: '',
                clientId: tempId,
                mode: LogSyncMode.hybrid,
                extra: {'temp_id': tempId, 'body': body, 'mime': ''},
              ),
        );
      }
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .watchOptimisticAck(tempId);
      return;
    }

    // Offline (or socket down): park the send in the outbox. The REST
    // endpoint creates the same row and broadcasts it; on reconnect the
    // thread refetches and the metadata client_temp_id swaps the bubble.
    final ownerId = auth.user?.id;
    if (ownerId == null) return;
    await ref
        .read(outboxStoreProvider)
        .add(
          ownerId: ownerId,
          kind: 'message.send',
          method: 'POST',
          path: '/messaging/conversations/${widget.conversationId}/messages/',
          body: payload,
          dedupeKey: 'message.send:$tempId',
        );
    await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
  }

  void _handleTyping(String value) {
    final socket = ref.read(chatSocketProvider(widget.conversationId));
    if (socket == null) return;
    if (value.isNotEmpty) {
      socket.sendTypingStart();
    } else {
      socket.sendTypingStop();
    }
  }

  Future<void> _onAttachmentTap(String type) async {
    switch (type) {
      case 'camera':
        final file = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (file != null) _setPendingMedia(file, isImage: true);
        break;
      case 'photo':
        final file = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (file != null) _setPendingMedia(file, isImage: true);
        break;
      case 'video':
        final file = await _imagePicker.pickVideo(source: ImageSource.gallery);
        if (file != null) _setPendingMedia(file, isImage: false);
        break;
      case 'file':
        final picked = await FilePicker.pickFiles(type: FileType.any);
        if (picked.isNotEmpty) {
          final f = picked.first;
          final path = f.path;
          if (path != null) {
            _setPendingMedia(
              XFile(path, name: f.name),
              isImage: false,
              isDocument: true,
            );
          }
        }
        break;
      case 'voice':
        _showVoiceRecorder();
        break;
    }
  }

  void _setPendingMedia(
    XFile file, {
    required bool isImage,
    bool isDocument = false,
  }) {
    setState(() {
      _pendingMedia = file;
      _pendingMediaIsImage = isImage;
      _pendingMediaIsDocument = isDocument;
      _viewOncePending = false;
    });
  }

  void _clearPendingMedia() {
    setState(() {
      _pendingMedia = null;
      _pendingMediaIsImage = false;
      _pendingMediaIsDocument = false;
      _viewOncePending = false;
    });
  }

  void _showThemePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _ChatThemeSheet(
        currentBg: _bgColor,
        currentSender: _senderColor,
        currentReceiver: _receiverColor,
        onApply: (bg, sender, receiver) {
          setState(() {
            _bgColor = bg;
            _senderColor = sender;
            _receiverColor = receiver;
          });
          Navigator.pop(ctx);
          unawaited(_persistConversationTheme(bg, sender, receiver));
        },
      ),
    );
  }

  /// Send the staged photo/video/document optimistically (same pattern as
  /// voice notes): the bubble appears immediately with a local preview,
  /// the upload + socket send run in the background, the echo swaps in the
  /// server copy, and failures flip the bubble to a tappable retry.
  void _sendPendingMedia() {
    final file = _pendingMedia;
    if (file == null) return;
    final guessed = mediaKindForFileName(file.name);
    // View-once only makes sense for photo/video/voice — never documents.
    // The toggle also doesn't render for documents (see preview bar);
    // effectiveViewOnce is the final guard either way.
    final viewOnce = effectiveViewOnce(
      requested: _viewOncePending,
      kind: guessed.kind,
    );
    final temp = _buildTempMediaMessage(
      file: file,
      kind: guessed.kind,
      mime: guessed.mime,
      viewOnce: viewOnce,
    );
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .addOptimisticMessage(temp);
    setState(() {
      _pendingMedia = null;
      _pendingMediaIsDocument = false;
      _viewOncePending = false;
    });
    _scrollToBottom();
    unawaited(_uploadMediaMessage(temp.id, file.path, file.name, viewOnce));
  }

  Message _buildTempMediaMessage({
    required XFile file,
    required String kind,
    required String mime,
    required bool viewOnce,
  }) {
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    final primaryId = _myPrimaryId ?? '';
    return Message(
      id: 'temp-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: primaryId,
      messageType: kind,
      body: '',
      mediaUrl: '',
      mediaMime: mime,
      fileName: file.name,
      viewOnce: viewOnce,
      metadata: {
        kPendingUploadKey: true,
        kUploadFailedKey: false,
        kLocalPathKey: file.path,
      },
      senderData: ParticipantData(
        userId: primaryId,
        username: profile?.username ?? '',
        displayName: profile?.displayName ?? 'You',
        avatarUrl: profile?.avatarUrl ?? '',
      ),
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Queue a media/voice message for replay: first the file upload, then
  /// the REST send with the placeholder URL the upload op resolves.
  Future<bool> _queueMediaMessage({
    required String tempId,
    required String path,
    required String fileName,
    required Map<String, dynamic> Function(String mediaUrl) buildPayload,
    String kind = 'photo',
    String mime = '',
    String bodyText = '',
    int? durationMs,
  }) async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return false;
    final mode = await logSyncMode();
    if (mode == LogSyncMode.offline) {
      final record = await ref
          .read(mediaOutboxQueuerProvider)
          .saveLocalOnly(
            ownerId: ownerId,
            targetType: 'chat_message',
            targetId: widget.conversationId,
            kind: kind,
            filePath: path,
            filename: fileName,
            clientId: tempId,
            durationMs: durationMs,
            extra: {
              'temp_id': tempId,
              'body': bodyText,
              'mime': mime,
              'duration_ms': ?durationMs,
            },
          );
      if (record == null) return false;
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .markQueuedOffline(tempId);
      return true;
    }
    final placeholder = 'client:upload-$tempId';
    final uploaded = await ref
        .read(mediaOutboxQueuerProvider)
        .queue(
          ownerId: ownerId,
          kind: 'message.media_upload',
          path: '/messaging/upload/',
          filePath: path,
          filename: fileName,
          fields: const {'_file_field': 'file'},
          tempId: placeholder,
          dedupeKey: 'message.media_upload:$tempId',
          mode: mode,
          targetType: 'chat_message',
          targetId: widget.conversationId,
          durationMs: durationMs,
        );
    if (!uploaded) return false;
    await ref
        .read(outboxStoreProvider)
        .add(
          ownerId: ownerId,
          kind: 'message.send',
          method: 'POST',
          path: '/messaging/conversations/${widget.conversationId}/messages/',
          body: buildPayload(placeholder),
          dedupeKey: 'message.send:$tempId',
        );
    await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .markQueuedOffline(tempId);
    return true;
  }

  Future<void> _uploadMediaMessage(
    String tempId,
    String path,
    String fileName,
    bool viewOnce,
  ) async {
    try {
      final dio = ref.read(apiClientProvider4).dio;
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: fileName),
      });
      final response = await dio.post(
        '/messaging/upload/',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0) {
            ref
                .read(messagesProvider(widget.conversationId).notifier)
                .setUploadProgress(tempId, sent / total);
          }
        },
      );
      final data = response.data['data'] as Map<String, dynamic>;
      final mime = (data['mime'] as String?) ?? '';
      final kind = mediaKindForMime(mime);
      final socket = ref.read(chatSocketProvider(widget.conversationId));
      if (socket == null) {
        throw StateError('Chat socket unavailable');
      }
      socket.sendMessagePayload(
        buildOutgoingMediaPayload(
          kind: kind,
          mediaUrl: (data['url'] as String?) ?? '',
          mediaMime: mime,
          fileName: fileName,
          viewOnce: viewOnce,
        ),
      );
      if (await logSyncMode() == LogSyncMode.hybrid) {
        final ownerId = ref.read(authProvider).user?.id;
        if (ownerId != null) {
          await ref
              .read(mediaOutboxQueuerProvider)
              .saveLocalOnly(
                ownerId: ownerId,
                targetType: 'chat_message',
                targetId: widget.conversationId,
                kind: kind,
                filePath: path,
                filename: fileName,
                clientId: tempId,
                mode: LogSyncMode.hybrid,
                extra: {'temp_id': tempId, 'body': '', 'mime': mime},
              );
        }
      }
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .watchOptimisticAck(tempId);
    } catch (e) {
      if (!mounted) return;
      final notifier = ref.read(
        messagesProvider(widget.conversationId).notifier,
      );
      final alreadyQueued = ref
          .read(messagesProvider(widget.conversationId))
          .messages
          .any((m) => m.id == tempId && m.metadata[kQueuedOfflineKey] == true);
      if (!alreadyQueued &&
          (e is DioException || e is StateError) &&
          await _queueMediaMessage(
            tempId: tempId,
            path: path,
            fileName: fileName,
            kind: _tempKindFor(tempId) ?? 'photo',
            mime: _tempMimeFor(tempId),
            buildPayload: (url) => buildOutgoingMediaPayload(
              kind: _tempKindFor(tempId) ?? 'photo',
              mediaUrl: url,
              mediaMime: _tempMimeFor(tempId),
              fileName: fileName,
              viewOnce: viewOnce,
              metadata: {kClientTempIdKey: tempId},
            ),
          )) {
        return;
      }
      notifier.setMessageUploadState(tempId, uploading: true, failed: true);
    }
  }

  String? _tempKindFor(String tempId) {
    for (final m
        in ref.read(messagesProvider(widget.conversationId)).messages) {
      if (m.id == tempId) return m.messageType;
    }
    return null;
  }

  String _tempMimeFor(String tempId) {
    for (final m
        in ref.read(messagesProvider(widget.conversationId)).messages) {
      if (m.id == tempId) return m.mediaMime;
    }
    return '';
  }

  void _showVoiceRecorder() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => VoiceNoteRecorder(
        // Real-recording mode: stopping captures a temp .m4a. The chat
        // screen then shows its own preview bar (play/seek/delete/send)
        // instead of sending immediately.
        onRecorded: (filePath, durationMs) async {
          Navigator.of(sheetCtx).pop();
          if (!mounted) return;
          setState(() {
            _pendingVoicePath = filePath;
            _pendingVoiceDurationMs = durationMs;
            _voiceViewOncePending = false;
          });
        },
        onCancel: () => Navigator.of(sheetCtx).pop(),
      ),
    );
  }

  void _discardPendingVoice() {
    final path = _pendingVoicePath;
    setState(() {
      _pendingVoicePath = null;
      _pendingVoiceDurationMs = 0;
      _voiceViewOncePending = false;
    });
    if (path != null) {
      File(path).delete().ignore();
    }
  }

  /// Send the previewed voice note: insert an optimistic temp bubble
  /// immediately (uploading spinner), then upload + socket-send in the
  /// background. The socket echo replaces the temp bubble (see
  /// `MessagesNotifier.addMessage`); an upload failure marks it failed so
  /// tapping it retries.
  void _sendPendingVoice() {
    final path = _pendingVoicePath;
    if (path == null) return;
    final durationMs = _pendingVoiceDurationMs;
    final viewOnce = effectiveViewOnce(
      requested: _voiceViewOncePending,
      kind: 'voice',
    );
    final temp = _buildTempVoiceMessage(
      path: path,
      durationMs: durationMs,
      viewOnce: viewOnce,
    );
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .addOptimisticMessage(temp);
    setState(() {
      _pendingVoicePath = null;
      _pendingVoiceDurationMs = 0;
      _voiceViewOncePending = false;
    });
    _scrollToBottom();
    unawaited(_uploadVoiceMessage(temp.id, path, durationMs, viewOnce));
  }

  Message _buildTempVoiceMessage({
    required String path,
    required int durationMs,
    required bool viewOnce,
  }) {
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    final primaryId = _myPrimaryId ?? '';
    return Message(
      id: 'temp-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: primaryId,
      messageType: 'voice',
      body: '',
      mediaUrl: '',
      mediaMime: 'audio/mp4',
      fileName: path.split('/').last,
      viewOnce: viewOnce,
      metadata: {
        'duration_ms': durationMs,
        kPendingUploadKey: true,
        kUploadFailedKey: false,
        kLocalPathKey: path,
      },
      senderData: ParticipantData(
        userId: primaryId,
        username: profile?.username ?? '',
        displayName: profile?.displayName ?? 'You',
        avatarUrl: profile?.avatarUrl ?? '',
      ),
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  Future<void> _uploadVoiceMessage(
    String tempId,
    String path,
    int durationMs,
    bool viewOnce,
  ) async {
    try {
      final dio = ref.read(apiClientProvider4).dio;
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          path,
          filename: path.split('/').last,
        ),
      });
      final response = await dio.post(
        '/messaging/upload/',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0) {
            ref
                .read(messagesProvider(widget.conversationId).notifier)
                .setUploadProgress(tempId, sent / total);
          }
        },
      );
      final data = response.data['data'] as Map<String, dynamic>;
      final mime = (data['mime'] as String?)?.isNotEmpty == true
          ? data['mime'] as String
          : 'audio/mp4';
      final socket = ref.read(chatSocketProvider(widget.conversationId));
      if (socket == null) {
        throw StateError('Chat socket unavailable');
      }
      socket.sendMessagePayload(
        buildOutgoingMediaPayload(
          kind: 'voice',
          mediaUrl: (data['url'] as String?) ?? '',
          mediaMime: mime,
          fileName: path.split('/').last,
          viewOnce: viewOnce,
          metadata: {'duration_ms': durationMs},
        ),
      );
      if (await logSyncMode() == LogSyncMode.hybrid) {
        final ownerId = ref.read(authProvider).user?.id;
        if (ownerId != null) {
          await ref
              .read(mediaOutboxQueuerProvider)
              .saveLocalOnly(
                ownerId: ownerId,
                targetType: 'chat_message',
                targetId: widget.conversationId,
                kind: 'voice',
                filePath: path,
                filename: path.split('/').last,
                clientId: tempId,
                durationMs: durationMs,
                mode: LogSyncMode.hybrid,
                extra: {
                  'temp_id': tempId,
                  'body': '',
                  'mime': mime,
                  'duration_ms': durationMs,
                },
              );
        }
      }
      // The socket echo (server message) normally replaces the temp bubble
      // via MessagesNotifier.addMessage matching. Arm the ack watchdog so
      // a lost echo reconciles over REST (or fails retryably) instead of
      // spinning forever.
      ref
          .read(messagesProvider(widget.conversationId).notifier)
          .watchOptimisticAck(tempId);
    } catch (e) {
      if (!mounted) return;
      final notifier = ref.read(
        messagesProvider(widget.conversationId).notifier,
      );
      final alreadyQueued = ref
          .read(messagesProvider(widget.conversationId))
          .messages
          .any((m) => m.id == tempId && m.metadata[kQueuedOfflineKey] == true);
      if (!alreadyQueued &&
          (e is DioException || e is StateError) &&
          await _queueMediaMessage(
            tempId: tempId,
            path: path,
            fileName: path.split('/').last,
            kind: 'voice',
            mime: 'audio/mp4',
            durationMs: durationMs,
            buildPayload: (url) => buildOutgoingMediaPayload(
              kind: 'voice',
              mediaUrl: url,
              mediaMime: 'audio/mp4',
              fileName: path.split('/').last,
              viewOnce: viewOnce,
              metadata: {'duration_ms': durationMs, kClientTempIdKey: tempId},
            ),
          )) {
        return;
      }
      notifier.setMessageUploadState(tempId, uploading: true, failed: true);
    }
  }

  /// Retry a failed optimistic bubble (voice note or staged media).
  void _retryMediaUpload(Message temp) {
    // Already queued offline: a manual retry would duplicate the send.
    if (temp.metadata[kQueuedOfflineKey] == true) return;
    final path = temp.metadata[kLocalPathKey] as String?;
    if (path == null || path.isEmpty) return;
    ref
        .read(messagesProvider(widget.conversationId).notifier)
        .setMessageUploadState(temp.id, uploading: true, failed: false);
    if (temp.messageType == 'voice') {
      final durationMs = (temp.metadata['duration_ms'] as num?)?.toInt() ?? 0;
      unawaited(_uploadVoiceMessage(temp.id, path, durationMs, temp.viewOnce));
    } else {
      unawaited(
        _uploadMediaMessage(temp.id, path, temp.fileName, temp.viewOnce),
      );
    }
  }

  // ── Buddy promotion ───────────────────────────────────────────────────────
  //
  // A Find-a-Buddy chat is a DM with no commitment behind it. Promotion asks
  // the other person to confirm, and only then does the backend flip them to
  // confirmed buddies. Three states, and the user should never have to guess
  // which one they are in:
  //   * no promotion yet      → offer the ask
  //   * pending               → "waiting on them", with a way to call it off
  //   * accepted              → "Now buddies", and the action disappears
  // A thread where they asked *me* is the same pending state from this side;
  // the accept/decline decision lives in their copy of the app.

  Future<void> _promote() async {
    if (_promoting) return;
    setState(() => _promoting = true);
    final err = await ref
        .read(conversationsProvider.notifier)
        .promoteConversation(widget.conversationId);
    // Re-read the thread so the banner flips to its new state whether or not
    // the active filter kept the row.
    await _ensureConversation(force: true);
    if (!mounted) return;
    setState(() => _promoting = false);
    showToast(
      context,
      err ?? 'Sent — waiting on them to say yes.',
      type: err == null ? ToastType.success : ToastType.error,
    );
  }

  Widget _promotionBanner(Conversation? convo) {
    final status = convo?.promotionStatus;
    final promoted = convo?.origin == 'buddy' || convo?.promotedAt != null;
    if (promoted || status == 'accepted') {
      return const _BuddyBanner(
        icon: Icons.check_circle_outline,
        color: BuddyColors.green,
        label: 'Now buddies',
      );
    }
    if (status == 'pending') {
      return const _BuddyBanner(
        icon: Icons.hourglass_top,
        color: BuddyColors.gold,
        label: 'Buddy request pending — waiting on them',
      );
    }
    if (status == 'declined') {
      return _BuddyBanner(
        icon: Icons.remove_circle_outline,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        label: 'Buddy request declined',
      );
    }
    if (convo == null || !convo.promotable) return const SizedBox.shrink();
    return _BuddyBanner(
      icon: Icons.handshake_outlined,
      color: BuddyColors.green,
      label: _promoting ? 'Sending…' : 'Promote to main chat',
      action: _promoting
          ? null
          : _PromoteAction(
              key: const ValueKey('chat-promote-action'),
              onPressed: _promote,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messagesState = ref.watch(messagesProvider(widget.conversationId));
    final conversationsState = ref.watch(conversationsProvider);
    // Watch auth so the thread re-aligns the moment user/profile land,
    // instead of staying flipped from the token-only cold-start state.
    final auth = ref.watch(authProvider);
    final myIds = myUserIds(
      authUserId: auth.user?.id,
      profileUserId: auth.profile?.userId,
    );
    final convo =
        conversationsState.conversations
            .where((c) => c.id == widget.conversationId)
            .firstOrNull ??
        _convo;

    final myUsername = (auth.profile?.username ?? '').trim();
    // Single source of truth for the conversation's identity. Use [identity]
    // everywhere (title, subtitle, avatar, and the `other` used for
    // profile/block/report) so they can never disagree. The previous code
    // built `other` with the full id set but passed a single id to
    // ConversationIdentity.of, so the header could show self or disagree
    // between title and subtitle.
    final identity = ConversationIdentity.resolve(
      convo,
      myIds: myIds,
      myUsername: myUsername,
    );
    final partner = identity.partner;
    final title = identity.name;
    final isGroupChat = identity.isGroup;

    final displayMessages = messagesState.messages.reversed.toList();
    // Conversation appearance background drives the scaffold; bubble fills
    // are composited over it (see MessageBubble palette).
    final effectiveChatBg =
        _bgColor ?? Theme.of(context).scaffoldBackgroundColor;
    // Text that sits directly on the (possibly custom) conversation
    // background must derive from that background's luminance — theme
    // onSurfaceVariant can be invisible on a dark custom background.
    final onChatBg = readableTextColor(effectiveChatBg);
    final onChatBgMuted = contrastingColor(
      effectiveChatBg,
      Theme.of(context).colorScheme.onSurfaceVariant,
    );

    return Scaffold(
      backgroundColor: effectiveChatBg,
      appBar: AppBar(
        backgroundColor: effectiveChatBg,
        foregroundColor: onChatBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            GestureDetector(
              onTap: () {
                final username = partner?.username;
                if (username != null && username.isNotEmpty) {
                  context.push('/$username');
                }
              },
              child: CircleAvatar(
                radius: 18,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                backgroundImage: identity.avatarUrl.isNotEmpty
                    ? NetworkImage(identity.avatarUrl)
                    : null,
                child: identity.avatarUrl.isEmpty
                    ? Text(
                        (title.isNotEmpty ? title[0] : '?').toUpperCase(),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: onChatBg,
                    ),
                  ),
                  if (messagesState.isTyping)
                    const Text(
                      'typing...',
                      style: TextStyle(fontSize: 11, color: BuddyColors.green),
                    )
                  else if (isGroupChat)
                    Text(
                      '${identity.participantCount} members',
                      style: TextStyle(fontSize: 11, color: onChatBgMuted),
                    )
                  else
                    Text(
                      partner?.username ?? '',
                      style: TextStyle(fontSize: 11, color: onChatBgMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isSelectingMessages ? Icons.close : Icons.done_all),
            tooltip: _isSelectingMessages ? 'Exit select' : 'Select messages',
            onPressed: () {
              if (_isSelectingMessages) {
                _clearMessageSelection();
              } else {
                setState(() => _selectMode = true);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.call),
            tooltip: 'Audio call',
            onPressed: () => _startCall('audio'),
          ),
          IconButton(
            icon: const Icon(Icons.videocam_outlined),
            tooltip: 'Video call',
            onPressed: () => _startCall('video'),
          ),
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Chat theme',
            onPressed: () => _showThemePicker(),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Conversation options',
            onPressed: () => _showConversationMenu(
                isGroupChat ? null : partner?.username,
                convo,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.fromBuddyMessages) _promotionBanner(convo),
          if (_isSelectingMessages)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.primaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Text(
                    '${_selectedMessageIds.length} selected',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.swap_horiz),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'forward', child: Text('Forward…')),
                      PopupMenuItem(value: 'del_me', child: Text('Delete for me')),
                      PopupMenuItem(value: 'del_all', child: Text('Delete for everyone')),
                    ],
                    onSelected: (v) async {
                      if (v == 'forward') {
                        await _bulkForwardSelected();
                        return;
                      }
                      final forEveryone = v == 'del_all';
                      await _bulkDeleteSelectedMessages(forEveryone: forEveryone);
                    },
                  ),
                  TextButton(
                    onPressed: _clearMessageSelection,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Container(
              color: effectiveChatBg,
              child: messagesState.isLoading && displayMessages.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: BuddyColors.green,
                      ),
                    )
                  : displayMessages.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 120),
                        Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.chat_bubble_outline,
                                size: 48,
                                color: onChatBgMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Say hello!',
                                style: TextStyle(color: onChatBgMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      itemCount: displayMessages.length,
                      itemBuilder: (_, index) {
                        final msg = displayMessages[index];
                        // Ids are authoritative; username is the cold-start
                        // fallback when neither auth id has landed yet.
                        final isMine =
                            isMineMessage(msg, myIds) ||
                            (myUsername.isNotEmpty &&
                                msg.senderData.username.toLowerCase() ==
                                    myUsername);
                        final nextMsg = index < displayMessages.length - 1
                            ? displayMessages[index + 1]
                            : null;
                        final showSender =
                            !isMine &&
                            (nextMsg == null ||
                                nextMsg.senderId != msg.senderId);

                        final msgKey = _messageKeys.putIfAbsent(
                          msg.id,
                          GlobalKey.new,
                        );
                        Widget bubble = MessageBubble(
                          message: msg,
                          isMine: isMine,
                          showSender: showSender,
                          senderBubbleColor: _senderColor,
                          receiverBubbleColor: _receiverColor,
                          conversationBackground: effectiveChatBg,
                          onOpenProfile: (username) =>
                              context.push('/$username'),
                          onReply: () => setState(() => _replyToMessage = msg),
                          onOpenViewOnce: _openViewOnce,
                          onCallAgain: _showCallAgainDialog,
                          onRetry: _retryMediaUpload,
                          onReact: (emoji) {
                            final socket = ref.read(
                              chatSocketProvider(widget.conversationId),
                            );
                            socket?.sendReact(msg.id, emoji);
                          },
                          onDelete: () {
                            ref
                                .read(
                                  messagesProvider(
                                    widget.conversationId,
                                  ).notifier,
                                )
                                .removeMessage(msg.id);
                          },
                          // No forward handler: the bubble action sheet
                          // omits Forward rather than showing a dead item.
                        );
                        final highlighted = _highlightedMessageId == msg.id
                            ? Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: BuddyColors.green,
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.all(2),
                                child: bubble,
                              )
                            : bubble;
                        final bool msgSelected =
                            _selectedMessageIds.contains(msg.id);
                        // Selection mode: checkbox + toggle on tap/long-press
                        // instead of swipe/action sheet. Otherwise unchanged.
                        final Widget tile = _isSelectingMessages
                            ? GestureDetector(
                                onTap: () => _toggleMessageSelect(msg.id),
                                onLongPress: () =>
                                    _toggleMessageSelect(msg.id),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Checkbox(
                                      value: msgSelected,
                                      onChanged: (_) =>
                                          _toggleMessageSelect(msg.id),
                                    ),
                                    Expanded(
                                      child: Container(
                                        color: msgSelected
                                            ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withValues(alpha: 0.10)
                                            : null,
                                        child: highlighted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : SwipeToReply(
                                onReply: () =>
                                    setState(() => _replyToMessage = msg),
                                child: highlighted,
                              );
                        return KeyedSubtree(
                          key: msgKey,
                          child: tile,
                        );
                      },
                    ),
            ),
          ),
          // Pending attachment preview — send with the send button.
          if (_pendingMedia != null)
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _pendingMediaIsImage
                        ? Image.file(
                            File(_pendingMedia!.path),
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const _AttachmentThumbIcon(),
                          )
                        : const _AttachmentThumbIcon(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _pendingMedia!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Attachment',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // View-once toggle — image/video/audio only (never documents)
                  if (!_pendingMediaIsDocument)
                    GestureDetector(
                      onTap: () =>
                          setState(() => _viewOncePending = !_viewOncePending),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _viewOncePending
                              ? BuddyColors.green
                              : Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: _viewOncePending
                              ? null
                              : Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.outlineVariant,
                                ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              size: 12,
                              color: _viewOncePending
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '1×',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _viewOncePending
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 18,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    onPressed: _clearPendingMedia,
                    tooltip: 'Discard',
                  ),
                ],
              ),
            ),
          if (_replyToMessage != null)
            ReplyPreview(
              message: _replyToMessage!,
              onDismiss: () => setState(() => _replyToMessage = null),
            ),
          if (_pendingVoicePath != null)
            _VoicePreviewBar(
              key: const ValueKey('voice-preview-bar'),
              filePath: _pendingVoicePath!,
              durationMs: _pendingVoiceDurationMs,
              viewOnce: _voiceViewOncePending,
              onToggleViewOnce: () => setState(
                () => _voiceViewOncePending = !_voiceViewOncePending,
              ),
              onDelete: _discardPendingVoice,
              onSend: _sendPendingVoice,
            ),
          // Fixed typing slot directly above the composer: always laid out
          // at kTypingIndicatorHeight so the composer never jumps.
          SizedBox(
            height: kTypingIndicatorHeight,
            child: messagesState.isTyping
                ? TypingIndicator(
                    userName: messagesState.typingUserName,
                    avatarUrl: messagesState.typingAvatarUrl,
                  )
                : const SizedBox.shrink(),
          ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: _showEmojiPicker
                      ? 0
                      : MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.add_circle_outline,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              backgroundColor: Colors.transparent,
                              builder: (_) =>
                                  AttachmentMenu(onSelect: _onAttachmentTap),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Add emoji',
                          icon: Icon(
                            _showEmojiPicker
                                ? Icons.keyboard_alt_outlined
                                : Icons.emoji_emotions_outlined,
                            color: _showEmojiPicker
                                ? BuddyColors.green
                                : Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () {
                            final opening = !_showEmojiPicker;
                            setState(() => _showEmojiPicker = opening);
                            if (opening) {
                              FocusScope.of(context).unfocus();
                            } else {
                              _focusNode.requestFocus();
                            }
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            focusNode: _focusNode,
                            onTap: () {
                              if (_showEmojiPicker) {
                                setState(() => _showEmojiPicker = false);
                              }
                            },
                            onChanged: (value) {
                              _handleTyping(value);
                              // The send/mic action depends on the current text.
                              // Rebuild immediately as the user types.
                              setState(() {});
                            },
                            onSubmitted: (_) => _sendMessage(),
                            maxLines: 5,
                            minLines: 1,
                            textInputAction: TextInputAction.newline,
                            decoration: const InputDecoration(
                              hintText: 'Message...',
                              border: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        // Upload progress lives on the optimistic bubbles
                        // themselves; no composer-level spinner needed.
                        if (!_canSend)
                          IconButton(
                            key: const ValueKey('composer-mic-button'),
                            icon: Icon(
                              Icons.mic_outlined,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            onPressed: _showVoiceRecorder,
                          )
                        else
                          IconButton(
                            key: const ValueKey('composer-send-button'),
                            tooltip: 'Send',
                            icon: Icon(
                              Icons.send_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            onPressed: () => _sendMessage(),
                          ),
                      ],
                    ),
                    if (_showEmojiPicker)
                      SizedBox(
                        height: 280,
                        child: EmojiPicker(
                          onEmojiSelected: (category, emoji) {
                            _insertEmoji(emoji.emoji);
                          },
                          onBackspacePressed: _backspaceEmoji,
                          config: Config(
                            height: 280,
                            checkPlatformCompatibility: true,
                            emojiViewConfig: EmojiViewConfig(
                              columns: 8,
                              emojiSizeMax: 32,
                              backgroundColor:
                                  Theme.of(context).colorScheme.surface,
                              buttonMode: ButtonMode.MATERIAL,
                            ),
                            categoryViewConfig: CategoryViewConfig(
                              initCategory: Category.RECENT,
                              recentTabBehavior: RecentTabBehavior.RECENT,
                              backgroundColor:
                                  Theme.of(context).colorScheme.surface,
                              indicatorColor:
                                  Theme.of(context).colorScheme.primary,
                              iconColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              iconColorSelected:
                                  Theme.of(context).colorScheme.primary,
                              backspaceColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              dividerColor:
                                  Theme.of(context).colorScheme.outlineVariant,
                            ),
                            bottomActionBarConfig: BottomActionBarConfig(
                              backgroundColor:
                                  Theme.of(context).colorScheme.surface,
                              buttonColor:
                                  Theme.of(context).colorScheme.surface,
                              buttonIconColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              showBackspaceButton: true,
                              showSearchViewButton: true,
                            ),
                            searchViewConfig: SearchViewConfig(
                              backgroundColor:
                                  Theme.of(context).colorScheme.surface,
                              buttonIconColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentThumbIcon extends StatelessWidget {
  const _AttachmentThumbIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.videocam_outlined,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

String _formatVoiceDuration(int ms) {
  final secs = ms ~/ 1000;
  return '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
}

/// Preview bar for a just-recorded voice note: play/pause, seek slider,
/// delete, view-once toggle, and Send. Nothing uploads until Send.
class _VoicePreviewBar extends StatefulWidget {
  final String filePath;
  final int durationMs;
  final bool viewOnce;
  final VoidCallback onToggleViewOnce;
  final VoidCallback onDelete;
  final VoidCallback onSend;

  const _VoicePreviewBar({
    super.key,
    required this.filePath,
    required this.durationMs,
    required this.viewOnce,
    required this.onToggleViewOnce,
    required this.onDelete,
    required this.onSend,
  });

  @override
  State<_VoicePreviewBar> createState() => _VoicePreviewBarState();
}

class _VoicePreviewBarState extends State<_VoicePreviewBar> {
  Player? _player;
  bool _opened = false;
  bool _playing = false;
  bool _loading = false;
  int _positionMs = 0;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  Duration? _streamDuration;

  int get _durationMs {
    final streamed = _streamDuration?.inMilliseconds ?? 0;
    return streamed > 0 ? streamed : widget.durationMs;
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_loading) return;
    try {
      if (!_opened) {
        setState(() => _loading = true);
        final player = Player();
        _player = player;
        _playingSub = player.stream.playing.listen((playing) {
          if (mounted) setState(() => _playing = playing);
        });
        _positionSub = player.stream.position.listen((pos) {
          if (mounted) setState(() => _positionMs = pos.inMilliseconds);
        });
        _durationSub = player.stream.duration.listen((dur) {
          if (mounted) setState(() => _streamDuration = dur);
        });
        await player.setVolume(100);
        await player.open(Media('file://${widget.filePath}'), play: false);
        _opened = true;
        if (!mounted) return;
        setState(() => _loading = false);
      }
      if (_playing) {
        await _player?.pause();
      } else {
        await _player?.play();
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final durationMs = _durationMs;
    final positionMs = _positionMs.clamp(0, durationMs == 0 ? 0 : durationMs);
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('voice-preview-play'),
            tooltip: _playing ? 'Pause' : 'Play',
            icon: _loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: cs.primary,
                    ),
                  )
                : Icon(
                    _playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    color: cs.primary,
                    size: 30,
                  ),
            onPressed: _togglePlay,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Slider(
                  key: const ValueKey('voice-preview-seek'),
                  value: durationMs == 0 ? 0 : positionMs.toDouble(),
                  max: durationMs == 0 ? 1 : durationMs.toDouble(),
                  onChanged: durationMs == 0
                      ? null
                      : (value) {
                          setState(() => _positionMs = value.toInt());
                          _player?.seek(Duration(milliseconds: value.toInt()));
                        },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatVoiceDuration(positionMs),
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      _formatVoiceDuration(durationMs),
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('voice-preview-viewonce'),
            tooltip: 'View once',
            icon: Icon(
              widget.viewOnce ? Icons.visibility : Icons.visibility_outlined,
              color: widget.viewOnce ? cs.primary : cs.onSurfaceVariant,
            ),
            onPressed: widget.onToggleViewOnce,
          ),
          IconButton(
            key: const ValueKey('voice-preview-delete'),
            tooltip: 'Delete recording',
            icon: Icon(Icons.delete_outline, color: cs.onSurfaceVariant),
            onPressed: widget.onDelete,
          ),
          FilledButton(
            key: const ValueKey('voice-preview-send'),
            onPressed: widget.onSend,
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: readableTextColor(BuddyColors.green),
            ),
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }
}

class _ChatThemeSheet extends StatefulWidget {
  final Color? currentBg;
  final Color? currentSender;
  final Color? currentReceiver;
  final void Function(Color? bg, Color? sender, Color? receiver) onApply;

  const _ChatThemeSheet({
    this.currentBg,
    this.currentSender,
    this.currentReceiver,
    required this.onApply,
  });

  @override
  State<_ChatThemeSheet> createState() => _ChatThemeSheetState();
}

class _ChatThemeSheetState extends State<_ChatThemeSheet> {
  late Color? _bg;
  late Color? _sender;
  late Color? _receiver;

  static const _bgPresets = [
    null,
    Color(0xFF1a1a2e),
    Color(0xFF0f0c29),
    Color(0xFF0b1a11),
    Color(0xFF2d1b0e),
    Color(0xFF1a0b2e),
    Color(0xFF0f172a),
    Color(0xFF1e1e1e),
  ];

  static const _bubblePresets = [
    null,
    Color(0xFF60a5fa),
    Color(0xFFa78bfa),
    Color(0xFFf472b6),
    Color(0xFF5eead4),
    Color(0xFFfb923c),
    Color(0xFFf87171),
    Color(0xFFffffff),
  ];

  @override
  void initState() {
    super.initState();
    _bg = widget.currentBg;
    _sender = widget.currentSender;
    _receiver = widget.currentReceiver;
  }

  @override
  Widget build(BuildContext context) {
    // Preview bubble text is computed exactly like the real bubbles
    // (fill composited over the preview background, then contrast-adjusted)
    // so the sheet never shows illegible preview text.
    final cs = Theme.of(context).colorScheme;
    final previewBg = _bg ?? cs.surface;
    // Default preview fills mirror MessageBubble's defaults: brand green
    // for own bubbles, the raised surface for theirs.
    final previewSenderFill = compositeOver(
      _sender ?? BuddyColors.green,
      previewBg,
    );
    final previewSenderText = contrastingColor(previewSenderFill, cs.onSurface);
    final previewReceiverFill = compositeOver(
      _receiver ?? cs.surfaceContainerHighest,
      previewBg,
    );
    final previewReceiverText = contrastingColor(
      previewReceiverFill,
      cs.onSurface,
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  // Preview
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: previewBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: previewSenderFill,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                                bottomLeft: Radius.circular(16),
                                bottomRight: Radius.circular(4),
                              ),
                            ),
                            child: Text(
                              'Hey! How is it going?',
                              style: TextStyle(
                                fontSize: 13,
                                color: previewSenderText,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: previewReceiverFill,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                                bottomLeft: Radius.circular(4),
                                bottomRight: Radius.circular(16),
                              ),
                            ),
                            child: Text(
                              'I am good, thanks!',
                              style: TextStyle(
                                fontSize: 13,
                                color: previewReceiverText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Background presets
                  Text(
                    'Background',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _bgPresets.map((c) {
                      final selected = _bg == c;
                      return GestureDetector(
                        onTap: () => setState(() => _bg = c),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: c ?? Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? BuddyColors.green
                                  : cs.outlineVariant,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                          child: c == null
                              ? Center(
                                  child: Text(
                                    'X',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Sender color
                  Text(
                    'Your bubble color',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _bubblePresets.map((c) {
                      final selected = _sender == c;
                      return GestureDetector(
                        onTap: () => setState(() => _sender = c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c ?? BuddyColors.green,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? BuddyColors.green
                                  : cs.outlineVariant,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: BuddyColors.green,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Receiver color
                  Text(
                    'Their bubble color',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _bubblePresets.map((c) {
                      final selected = _receiver == c;
                      return GestureDetector(
                        onTap: () => setState(() => _receiver = c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c ?? cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? BuddyColors.green
                                  : cs.outlineVariant,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: BuddyColors.green,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Apply button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => widget.onApply(_bg, _sender, _receiver),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BuddyColors.green,
                        foregroundColor: cs.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Apply Theme',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
