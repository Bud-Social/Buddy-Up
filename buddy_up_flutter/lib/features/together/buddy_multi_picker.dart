import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/envelope.dart';

final buddyPickerApiClientProvider = Provider<ApiClient>((_) => ApiClient());

class BuddyCandidate {
  final String username;
  final String displayName;
  final String? avatarUrl;

  const BuddyCandidate({
    required this.username,
    required this.displayName,
    this.avatarUrl,
  });

  factory BuddyCandidate.fromJson(Map<String, dynamic> json) {
    return BuddyCandidate(
      username: '${json['username'] ?? ''}',
      displayName: '${json['display_name'] ?? json['username'] ?? ''}',
      avatarUrl: json['avatar_url']?.toString(),
    );
  }
}

/// Search confirmed-buddy candidates by username/display name. Uses the
/// shared profile search endpoint; invite endpoints re-validate that each
/// chosen user is a confirmed buddy before creating anything.
Future<List<BuddyCandidate>> searchBuddyCandidates(
  Dio dio,
  String query,
) async {
  final q = query.trim();
  if (q.length < 2) return const [];
  final response = await dio.get(
    '/profiles/search/',
    queryParameters: {'q': q, 'limit': 12},
  );
  return dataList(
    response.data,
  ).map(BuddyCandidate.fromJson).where((c) => c.username.isNotEmpty).toList();
}

/// Multi-select buddy picker: search, tap results to chip them, Done
/// returns the chosen usernames (without '@'). Used by every “do it
/// together” flow so routines, countdowns and activities invite several
/// buddies the same way.
Future<List<String>> showBuddyMultiPicker({
  required BuildContext context,
  required WidgetRef ref,
  String title = 'Invite buddies',
  List<String> initial = const [],
}) async {
  final picked = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _BuddyMultiPickerSheet(
      title: title,
      initial: initial,
      dio: ref.read(buddyPickerApiClientProvider).dio,
    ),
  );
  return picked ?? const [];
}

class _BuddyMultiPickerSheet extends StatefulWidget {
  final String title;
  final List<String> initial;
  final Dio dio;

  const _BuddyMultiPickerSheet({
    required this.title,
    required this.initial,
    required this.dio,
  });

  @override
  State<_BuddyMultiPickerSheet> createState() => _BuddyMultiPickerSheetState();
}

class _BuddyMultiPickerSheetState extends State<_BuddyMultiPickerSheet> {
  final _controller = TextEditingController();
  final Set<String> _selected = {};
  List<BuddyCandidate> _results = const [];
  bool _searching = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    for (final raw in widget.initial) {
      final name = raw.trim().replaceFirst('@', '');
      if (name.isNotEmpty) _selected.add(name);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await searchBuddyCandidates(widget.dio, q);
        if (!mounted) return;
        setState(() {
          _results = results;
          _searching = false;
        });
      } catch (_) {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  void _toggle(BuddyCandidate candidate) {
    setState(() {
      if (_selected.contains(candidate.username)) {
        _selected.remove(candidate.username);
      } else {
        _selected.add(candidate.username);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Only confirmed buddies can accept. Tap results to add them.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search buddies by name or @username',
                border: OutlineInputBorder(),
              ),
              onChanged: _onQuery,
            ),
            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in _selected)
                    Chip(
                      label: Text('@$name'),
                      onDeleted: () => setState(() => _selected.remove(name)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            if (_searching)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_results.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in _results)
                      ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            c.displayName.isEmpty
                                ? '?'
                                : c.displayName[0].toUpperCase(),
                          ),
                        ),
                        title: Text(c.displayName),
                        subtitle: Text('@${c.username}'),
                        trailing: _selected.contains(c.username)
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : const Icon(Icons.add_circle_outline),
                        onTap: () => _toggle(c),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_selected.toList()),
              child: Text(
                _selected.isEmpty
                    ? 'Select buddies'
                    : 'Done (${_selected.length})',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
