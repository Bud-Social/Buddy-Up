import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/local_notes.dart';
import '../providers/settings_providers.dart';
import '../../../data/models/profile.dart';
import '../../../shared/widgets/button.dart';

/// Privacy: profile visibility, active status, anonymous posting.
class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  String _privacyLevel = 'public';
  bool _showActiveStatus = true;
  bool? _anonymousPosting;
  bool _isSavingPrivacy = false;
  bool _privacySaved = false;
  bool _loadedFromProfile = false;
  String _buddyVisibility = 'public';
  bool _incognito = false;
  bool _autoRoutines = true;
  bool _keepNotesLocal = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    if (profile != null) {
      _loadedFromProfile = true;
      _privacyLevel = profile.privacyLevel;
      _showActiveStatus = profile.showActiveStatus;
      _autoRoutines = profile.autoRoutinesEnabled;
    }
    Future.microtask(_loadSearchVisibility);
    keepNotesLocalEnabled().then((value) {
      if (mounted) setState(() => _keepNotesLocal = value);
    });
  }

  Future<void> _loadSearchVisibility() async {
    try {
      final repo = ref.read(settingsProfileRepoProvider);
      final raw = await repo.getSearchProfile();
      final data = raw['data'];
      if (data is Map<String, dynamic> && mounted) {
        setState(() {
          _buddyVisibility = (data['visibility'] as String?) ?? 'public';
          _incognito = data['incognito'] as bool? ?? false;
        });
      }
    } catch (_) {}
  }

  Future<void> _savePrivacy() async {
    if (_isSavingPrivacy) return;
    setState(() {
      _isSavingPrivacy = true;
      _privacySaved = false;
    });
    try {
      final repo = ref.read(settingsProfileRepoProvider);
      final updatedRaw = await repo.updateProfile(
        ProfileUpdatePayload(
          privacyLevel: _privacyLevel,
          showActiveStatus: _showActiveStatus,
          // Only send when the user touched it, so we never overwrite the
          // server value with a default.
          isAnonymousPosting: _anonymousPosting,
          autoRoutinesEnabled: _autoRoutines,
        ),
      );
      await repo.updateSearchProfile({
        'visibility': _buddyVisibility,
        'incognito': _incognito,
      });
      await setKeepNotesLocalEnabled(_keepNotesLocal);
      final updatedMap = updatedRaw is Map
          ? (updatedRaw['data'] is Map
              ? Map<String, dynamic>.from(updatedRaw['data'] as Map)
              : Map<String, dynamic>.from(updatedRaw))
          : <String, dynamic>{};
      if (updatedMap.isNotEmpty) {
        await ref.read(authProvider.notifier).updateProfile(Profile.fromJson(updatedMap));
      }
      if (mounted) setState(() => _privacySaved = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSavingPrivacy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MainAppBar(title: 'Privacy'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Profile Visibility',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'public', label: Text('Public')),
                      ButtonSegment(value: 'private', label: Text('Private')),
                    ],
                    selected: {_privacyLevel},
                    onSelectionChanged: (sel) {
                      setState(() => _privacyLevel = sel.first);
                      _savePrivacy();
                    },
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Show Active Status',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Display when you are online',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    value: _showActiveStatus,
                    onChanged: (v) {
                      setState(() => _showActiveStatus = v);
                      _savePrivacy();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Anonymous Posting',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Post to the feed without showing your name',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    value: _anonymousPosting ?? false,
                    onChanged: _loadedFromProfile
                        ? (v) {
                            setState(() => _anonymousPosting = v);
                            _savePrivacy();
                          }
                        : null,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Suggest routines automatically',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Offer a routine when the same activity repeats on three different days',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    value: _autoRoutines,
                    onChanged: (v) {
                      setState(() => _autoRoutines = v);
                      _savePrivacy();
                    },
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Buddy Search',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'public', label: Text('Public')),
                      ButtonSegment(value: 'buddies', label: Text('Buddies')),
                      ButtonSegment(value: 'hidden', label: Text('Hidden')),
                    ],
                    selected: {_buddyVisibility},
                    onSelectionChanged: (sel) {
                      setState(() => _buddyVisibility = sel.first);
                      _savePrivacy();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Incognito Browsing',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Browse unseen — hides your online status and last seen',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    value: _incognito,
                    onChanged: (v) {
                      setState(() => _incognito = v);
                      _savePrivacy();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Keep notes on this device only',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Routine, activity and countdown notes stay on this phone and never upload. '
                      'Turning this off uploads notes again from then on.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    value: _keepNotesLocal,
                    onChanged: (v) {
                      setState(() => _keepNotesLocal = v);
                      _savePrivacy();
                    },
                  ),
                  const SizedBox(height: 4),
                  BuddyButton(
                    label: 'Save Privacy Settings',
                    variant: BuddyButtonVariant.secondary,
                    isLoading: _isSavingPrivacy,
                    fullWidth: true,
                    onPressed: _savePrivacy,
                  ),
                  if (_privacySaved) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Privacy settings saved',
                      style: TextStyle(color: buddyGreenText(context), fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
