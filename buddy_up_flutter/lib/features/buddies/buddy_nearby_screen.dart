import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/page_loader.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/avatar.dart';
import '../../shared/widgets/toast.dart';
import '../../shared/navigation/app_nav.dart';
import 'buddy_nearby_provider.dart';
import 'widgets/buddy_discovery_card.dart';
import '../messaging/providers/messaging_provider.dart';

const _intents = [
  'walk',
  'run',
  'gym',
  'hike',
  'live_cohost',
  'trainer',
  'coach',
  'book_club',
  'friend',
  'other',
];
const _modes = ['virtual', 'hybrid', 'in_person', 'neighbourhood'];
const _goalOptions = [
  'weight_loss',
  'muscle_gain',
  'endurance',
  'get_faster',
  'stay_consistent',
  'learn_sport',
  'rehabilitation',
  'have_fun',
];
const _visibilities = ['public', 'buddies', 'hidden'];

/// Grid width at which a 3rd column of discovery cards still reads.
const _tabletColumnsAt = 600.0;

class BuddyNearbyScreen extends ConsumerStatefulWidget {
  const BuddyNearbyScreen({super.key});

  @override
  ConsumerState<BuddyNearbyScreen> createState() => _BuddyNearbyScreenState();
}

class _BuddyNearbyScreenState extends ConsumerState<BuddyNearbyScreen> {
  SearchProfile? _mine;
  bool _editing = false;
  bool _saving = false;
  bool _uploading = false;
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  final _customIntent = TextEditingController();
  final _pace = TextEditingController();
  final _neighbourhood = TextEditingController();
  final _dietary = TextEditingController();
  final _religion = TextEditingController();
  final _political = TextEditingController();
  final _ethnicity = TextEditingController();
  List<String> _goals = [];
  List<String> _photos = [];
  String _visibility = 'public';
  bool _incognito = false;
  bool _showDistance = true;
  bool _showAgeRange = true;
  bool _showDietary = true;
  bool _showReligion = true;
  bool _showPolitical = true;
  bool _showEthnicity = true;
  final _scroll = ScrollController();
  final _editorKey = GlobalKey();

  void _openEditor() {
    setState(() => _editing = true);
    // Editor may have just mounted — defer scroll until after render.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _editorKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
        );
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    });
  }

  String _activeFilterLabel(BuddyNearbyState state) {
    final count = [state.goal, state.pace].where((v) => v != null && v.isNotEmpty).length + (state.sort != 'nearby' ? 1 : 0);
    return count == 0 ? 'Filters' : 'Filters ($count)';
  }

  Future<void> _openFilters(BuddyNearbyState state) async {
    final notifier = ref.read(buddyNearbyProvider.notifier);
    String sort = state.sort;
    String? goal = state.goal;
    String? pace = state.pace;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filters', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text('Sort by', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in const [
                    ('nearby', 'Nearby'),
                    ('recent', 'Recently active'),
                    ('looking', 'Looking now'),
                  ])
                    ChoiceChip(
                      label: Text(e.$2),
                      selected: sort == e.$1,
                      onSelected: (_) => setModal(() => sort = e.$1),
                    ),
                ]),
                const SizedBox(height: 14),
                Text('Goal', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final g in _goalOptions)
                    ChoiceChip(
                      label: Text(g.replaceAll('_', ' ')),
                      selected: goal == g,
                      onSelected: (_) => setModal(() => goal = goal == g ? null : g),
                    ),
                ]),
                const SizedBox(height: 14),
                Text('Pace', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in const ['easy', 'moderate', 'hard', 'competitive'])
                    ChoiceChip(
                      label: Text(p),
                      selected: pace == p,
                      onSelected: (_) => setModal(() => pace = pace == p ? null : p),
                    ),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  TextButton(
                    onPressed: () {
                      notifier.setGoal(null);
                      notifier.setPace(null);
                      notifier.setSort('nearby');
                      notifier.load();
                      Navigator.pop(ctx);
                    },
                    child: const Text('Clear'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      notifier.setGoal(goal);
                      notifier.setPace(pace);
                      notifier.setSort(sort);
                      notifier.load();
                      Navigator.pop(ctx);
                    },
                    child: const Text('Apply'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _previewProfile() {
    final name = _displayName.text.trim().isNotEmpty
        ? _displayName.text.trim()
        : (_mine?.displayName ?? 'Your buddy profile');
    final bio = _bio.text.trim();
    final intents = <String>[
      if (ref.read(buddyNearbyProvider).intent != null) ref.read(buddyNearbyProvider).intent!,
      if (_customIntent.text.trim().isNotEmpty) _customIntent.text.trim(),
      ..._goals,
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Profile preview', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(children: [
                Avatar(src: _photos.isNotEmpty ? _photos.first : null, alt: name, size: AvatarSize.lg),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  if ((_mine?.availableNow ?? false))
                    Text('Looking now', style: TextStyle(color: buddyGreenText(context), fontSize: 12, fontWeight: FontWeight.w600)),
                  Text(_showDistance ? 'Distance: shown to nearby users' : 'Distance: hidden', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 12)),
                ])),
              ]),
              if (bio.isNotEmpty) ...[const SizedBox(height: 10), Text(bio)],
              if (intents.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final i in intents.take(6)) Chip(label: Text(i.replaceAll('_', ' '), style: const TextStyle(fontSize: 11)))]),
              ],
              const SizedBox(height: 8),
              Text('Visibility: $_visibility${_incognito ? ' · Incognito' : ''}', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 12)),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }



  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(buddyNearbyProvider.notifier).load());
    _loadMine();
  }

  Future<void> _loadMine() async {
    try {
      final raw = await ref.read(profileRepositoryProvider).getSearchProfile();
      final data = raw['data'];
      if (data is Map<String, dynamic> && mounted) {
        final sp = SearchProfile.fromJson(data);
        // Default display name = linked account's.
        var name = sp.displayName;
        if (name.trim().isEmpty) {
          try {
            final me = await ref.read(profileRepositoryProvider).getMyProfile();
            name = me.displayName.isNotEmpty ? me.displayName : me.username;
          } catch (_) {}
        }
        final notifier = ref.read(buddyNearbyProvider.notifier);
        if (sp.searchRadiusKm != null) {
          notifier.setRadius(sp.searchRadiusKm);
        }
        // Restore the saved filters into provider state so a later Save
        // doesn't wipe them (save reads intent/mode from provider).
        if (sp.intents.isNotEmpty) notifier.setIntent(sp.intents.first);
        if (sp.modes.isNotEmpty) notifier.setMode(sp.modes.first);
        if (sp.pace.isNotEmpty) notifier.setPace(sp.pace);
        setState(() {
          _mine = sp;
          // Start collapsed when a saved profile already exists.
          _editing = sp.intents.isEmpty && sp.bio.trim().isEmpty && sp.goals.isEmpty;
          _displayName.text = name;
          _bio.text = sp.bio;
          _customIntent.text = sp.customIntent;
          _goals = [...sp.goals];
          _photos = [...sp.photos];
          _pace.text = sp.pace;
          _neighbourhood.text = sp.neighbourhood;
          _dietary.text = sp.dietaryPreference;
          _religion.text = sp.religion;
          _political.text = sp.politicalLeaning;
          _ethnicity.text = sp.ethnicity;
          _visibility = sp.visibility;
          _incognito = sp.incognito;
          _showDistance = sp.showDistance;
          _showAgeRange = sp.showAgeRange;
          _showDietary = sp.showDietaryPreference;
          _showReligion = sp.showReligion;
          _showPolitical = sp.showPoliticalLeaning;
          _showEthnicity = sp.showEthnicity;
        });
        // Auto-detect location so nearby ranking works without extra taps.
        // The user still controls whether distance is shown on their profile.
        if (ref.read(buddyNearbyProvider).lat == null) {
          _locate(silent: true);
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    _customIntent.dispose();
    _pace.dispose();
    _neighbourhood.dispose();
    _dietary.dispose();
    _religion.dispose();
    _political.dispose();
    _ethnicity.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _locate({bool silent = false}) async {
    final notifier = ref.read(buddyNearbyProvider.notifier);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!silent && mounted) {
          showToast(
            context,
            'Turn on location services to find buddies near you.',
            type: ToastType.error,
          );
        }
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (!silent && mounted) {
          showToast(
            context,
            'Location blocked — allow it in system settings.',
            type: ToastType.error,
          );
        }
        return;
      }
      if (perm == LocationPermission.denied) return;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 10),
        ),
      );
      notifier.setCoords(pos.latitude, pos.longitude);
      await notifier.persistSearchProfile();
      notifier.load();
    } catch (_) {
      if (!silent && mounted) {
        showToast(
          context,
          'Could not get your location. Try again.',
          type: ToastType.error,
        );
      }
    }
  }

  Future<void> _addPhotos() async {
    final remaining = 4 - _photos.length;
    if (remaining <= 0) {
      showToast(
        context,
        'Up to 4 search profile photos.',
        type: ToastType.error,
      );
      return;
    }
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty) return;
    setState(() => _uploading = true);
    try {
      final dio = ApiClient().dio;
      for (final x in picked.take(remaining)) {
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(x.path, filename: x.name),
        });
        final res = await dio.post('/messaging/upload/', data: form);
        final url = res.data?['data']?['url'] as String?;
        if (url != null && url.isNotEmpty) {
          setState(() => _photos = [..._photos, url].take(4).toList());
        }
      }
    } catch (_) {
      if (mounted) {
        showToast(context, 'Photo upload failed.', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save({bool? looking}) async {
    final notifier = ref.read(buddyNearbyProvider.notifier);
    final current = ref.read(buddyNearbyProvider);
    setState(() => _saving = true);
    try {
      final intent = current.intent ?? (_mine?.intents.isNotEmpty == true ? _mine!.intents.first : null);
      final mode = current.mode ?? (_mine?.modes.isNotEmpty == true ? _mine!.modes.first : null);
      final body = <String, dynamic>{
        'intents': intent != null ? [intent] : <String>[],
        'display_name': _displayName.text.trim(),
        'bio': _bio.text.trim(),
        'goals': _goals,
        'photos': _photos,
        'pace': _pace.text.trim(),
        'neighbourhood': _neighbourhood.text.trim(),
        'visibility': _visibility,
        'incognito': _incognito,
        'show_distance': _showDistance,
        'dietary_preference': _dietary.text.trim(),
        'religion': _religion.text.trim(),
        'political_leaning': _political.text.trim(),
        'ethnicity': _ethnicity.text.trim(),
        'show_age_range': _showAgeRange,
        'show_dietary_preference': _showDietary,
        'show_religion': _showReligion,
        'show_political_leaning': _showPolitical,
        'show_ethnicity': _showEthnicity,
        // null = auto radius, otherwise 5 / 10.
        'search_radius_km': current.radiusKm,
      };
      if (intent == 'other') {
        body['custom_intent'] = _customIntent.text.trim();
      }
      if (mode != null) body['modes'] = [mode];
      if (looking != null) body['available_now'] = looking;
      final lat = current.lat;
      if (lat != null) body['latitude'] = lat;
      final lng = current.lng;
      if (lng != null) body['longitude'] = lng;
      final raw = await ref
          .read(profileRepositoryProvider)
          .updateSearchProfile(body);
      final data = raw['data'];
      if (data is Map<String, dynamic> && mounted) {
        final sp = SearchProfile.fromJson(data);
        final matches = data['match_count'];
        final count = matches is int
            ? matches
            : (matches as num?)?.toInt() ?? 0;
        notifier.setMatchCount(count);
        setState(() {
          _mine = sp;
          _editing = false;
          _goals = [...sp.goals];
          _photos = [...sp.photos];
          _visibility = sp.visibility;
          _incognito = sp.incognito;
          _showDistance = sp.showDistance;
        });
        if (looking == true && count > 0) {
          showToast(
            context,
            '$count buddie(s) nearby looking too 👀',
            type: ToastType.success,
          );
        } else {
          showToast(context, 'Search profile saved.', type: ToastType.success);
        }
      }
      await notifier.load();
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Could not save search profile.',
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Like a buddy from the grid. Optimistic in the notifier (the heart flips
  /// before the request lands) so this only reports a refusal.
  Future<void> _toggleLike(String username) async {
    final err = await ref
        .read(buddyNearbyProvider.notifier)
        .toggleLike(username);
    if (err != null && mounted) showToast(context, err, type: ToastType.error);
  }

  Future<void> _openMessage(String username) async {
    if (username.isEmpty) return;
    // Start (or fetch existing) 1-to-1 conversation, then open the chat
    // screen with the real conversation id — it loads messages by id. From
    // discovery the thread belongs in Buddy messages, not the main tab, so
    // the ask is tagged `origin: discovery` for the Buddy-messages filter.
    try {
      final raw = await ref.read(messagingRepositoryProvider).startConversation(
        {
          'participants': [username],
          'origin': 'discovery',
        },
      );
      final data = raw['data'];
      final convoId = data is Map ? data['id'] as String? : null;
      if (!mounted) return;
      if (convoId != null && convoId.isNotEmpty) {
        context.push('/buddies/messages/$convoId');
      } else if (mounted) {
        showToast(context, 'Could not open chat.', type: ToastType.error);
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          _errorText(e, 'Like them first to start a chat.'),
          type: ToastType.error,
        );
      }
    }
  }

  /// The backend states its own refusals ("This profile is not open to buddy
  /// interests.") inside the response envelope — prefer those.
  static String _errorText(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final direct = data['message'] ?? data['detail'];
        if (direct is String && direct.isNotEmpty) return direct;
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(buddyNearbyProvider);
    final notifier = ref.read(buddyNearbyProvider.notifier);

    final columns = MediaQuery.of(context).size.width >= _tabletColumnsAt ? 3 : 2;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu),
          tooltip: 'Menu',
          onPressed: () => AppNav.open(context),
        ),
        title: const Text('Find a buddy'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Buddy messages',
            onPressed: () => context.push('/buddies/messages'),
          ),
          TextButton(
            onPressed: () => _save(looking: !(_mine?.availableNow == true)),
            child: Text(
              _mine?.availableNow == true ? 'Looking now ✓' : 'I’m looking now',
              style: TextStyle(color: buddyGreenText(context)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: buddyGreenText(context),
        onRefresh: () => notifier.load(),
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'I’m looking for',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final i in _intents)
                          ChoiceChip(
                            label: Text(i.replaceAll('_', ' ')),
                            selected: state.intent == i,
                            onSelected: (_) {
                              if (state.intent == i) {
                                notifier.load(clearIntent: true);
                              } else {
                                notifier.load(intent: i);
                              }
                            },
                            selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: state.intent == i
                                  ? BuddyColors.green
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    if (state.intent == 'other')
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextField(
                          controller: _customIntent,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Describe what you’re looking for…',
                            hintStyle: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in _modes)
                          ChoiceChip(
                            label: Text(m.replaceAll('_', ' ')),
                            selected: state.mode == m,
                            onSelected: (_) {
                              if (state.mode == m) {
                                notifier.load(clearMode: true);
                              } else {
                                notifier.load(mode: m);
                              }
                            },
                            selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: state.mode == m
                                  ? BuddyColors.green
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ChoiceChip(
                          label: const Text('Available now'),
                          selected: state.nowOnly,
                          onSelected: (v) {
                            notifier.setNowOnly(v);
                            notifier.load();
                          },
                          selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                          labelStyle: TextStyle(
                            color: state.nowOnly
                                ? BuddyColors.green
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Online'),
                          selected: state.onlineOnly,
                          onSelected: (v) {
                            notifier.setOnlineOnly(v);
                            notifier.load();
                          },
                          selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                          labelStyle: TextStyle(
                            color: state.onlineOnly
                                ? BuddyColors.green
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Has photo'),
                          selected: state.hasPhoto,
                          onSelected: (v) {
                            notifier.setHasPhoto(v);
                            notifier.load();
                          },
                          selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                          labelStyle: TextStyle(
                            color: state.hasPhoto
                                ? BuddyColors.green
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.tune, size: 14),
                          label: Text(_activeFilterLabel(state)),
                          onPressed: () => _openFilters(state),
                        ),
                        ActionChip(
                          avatar: Icon(
                            Icons.near_me,
                            size: 14,
                            color: state.lat != null
                                ? BuddyColors.green
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          label: Text(state.lat != null ? 'Near me ✓' : 'Near me'),
                          onPressed: () {
                            if (state.lat != null) {
                              notifier.setCoords(null, null);
                              notifier.load();
                            } else {
                              _locate();
                            }
                          },
                        ),
                        if (state.lat != null)
                          DropdownButton<double?>(
                            value: state.radiusKm,
                            hint: Text(
                              'Auto (5–10 km)',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(value: null, child: Text('Auto (5–10 km)')),
                              DropdownMenuItem(value: 5, child: Text('5 km')),
                              DropdownMenuItem(value: 10, child: Text('10 km')),
                            ],
                            onChanged: (v) {
                              notifier.setRadius(v);
                              notifier.load();
                            },
                          ),
                      ],
                    ),
                    if (_editing || _mine == null) ...[
                      if (_mine != null)
                        TextButton(
                          onPressed: () => setState(() => _editing = false),
                          child: const Text('Hide my search profile setup'),
                        ),
                      Container(key: _editorKey, child: _setupEditor()),
                    ] else
                      _profileSummary(state),
                  ],
                ),
              ),
            ),
            if (state.lat != null && state.geo != null && state.geo!.auto && state.geo!.message != null)
              SliverToBoxAdapter(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: buddyGreenText(context).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.place, size: 15, color: buddyGreenText(context)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nearby: ${state.geo!.radiusKm.toStringAsFixed(0)} km · ${state.geo!.density == 'dense' ? 'lots around you' : 'fewer around you'}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              state.geo!.message!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (state.matchCount > 0)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: buddyGreenText(context).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.group, size: 15, color: buddyGreenText(context)),
                      const SizedBox(width: 8),
                      Text(
                        '${state.matchCount} ${state.matchCount == 1 ? 'buddy' : 'buddies'} nearby',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            if (state.isLoading)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: PageLoader(fullScreen: false)))
            else if (state.error != null)
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: ErrorView(message: state.error!, onRetry: () => notifier.load())))
            else if (state.buddies.isEmpty)
              SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No buddies found yet.\nPick an intent above and turn on "Near me" to find buddies around you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 3 / 4,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _buddyCard(state, state.buddies[i]),
                    childCount: state.buddies.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _profileSummary(BuddyNearbyState state) {
    final mine = _mine!;
    final avatarSrc = mine.photos.isNotEmpty ? mine.photos.first : null;
    final intents = [
      ...mine.intents,
      if (mine.customIntent.isNotEmpty) mine.customIntent,
    ];
    return Card(
      margin: const EdgeInsets.only(top: 10),
      color: BuddyColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Avatar(
                  src: avatarSrc,
                  alt: mine.bio.isNotEmpty ? mine.bio : 'Me',
                  size: AvatarSize.md,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mine.displayName.isNotEmpty
                            ? mine.displayName
                            : 'Your buddy profile',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (mine.bio.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          mine.bio,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _editing = true),
                  child: Text(
                    'Edit',
                    style: TextStyle(color: buddyGreenText(context)),
                  ),
                ),
              ],
            ),
            if (intents.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final i in intents)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: buddyGreenText(context).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        i.replaceAll('_', ' '),
                        style: TextStyle(
                          color: buddyGreenText(context),
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (mine.ageBand.isNotEmpty)
                  Text(
                    mine.ageBand,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                Text(
                  mine.visibility == 'buddies'
                      ? 'Buddies only'
                      : mine.visibility[0].toUpperCase() +
                            mine.visibility.substring(1),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                if (mine.incognito)
                  Text(
                    'Incognito',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                Text(
                  mine.availableNow ? 'Looking now ✓' : 'Not looking',
                  style: TextStyle(
                    color: buddyGreenText(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  mine.showDistance ? 'Distance shown' : 'Distance hidden',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                if (state.matchCount > 0)
                  Text(
                    '${state.matchCount} ${state.matchCount == 1 ? 'buddy' : 'buddies'} nearby',
                    style: TextStyle(
                      color: buddyGreenText(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _previewProfile,
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Preview'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _openEditor,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit profile'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _setupEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _displayName,
          maxLength: 50,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            labelText: 'Display name (shown on buddy search)',
            hintText: 'e.g. Dawn Runner',
            hintStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _bio,
          maxLength: 500,
          maxLines: 3,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            hintText:
                'Find-buddy bio — e.g. easy 5k at 6am, all paces welcome…',
            hintStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'What I want to achieve (up to 5)',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in _goalOptions)
              ChoiceChip(
                label: Text(g.replaceAll('_', ' ')),
                selected: _goals.contains(g),
                onSelected: (_) {
                  setState(() {
                    if (_goals.contains(g)) {
                      _goals = _goals.where((x) => x != g).toList();
                    } else if (_goals.length < 5) {
                      _goals = [..._goals, g];
                    }
                  });
                },
                selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                labelStyle: TextStyle(
                  color: _goals.contains(g)
                      ? BuddyColors.green
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _pace,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  labelText: 'Pace',
                  hintText: 'Easy / steady / brisk',
                  hintStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_photos.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      _photos[i],
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => setState(
                        () => _photos = _photos
                            .where((u) => u != _photos[i])
                            .toList(),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        TextButton.icon(
          onPressed: _uploading ? null : _addPhotos,
          icon: _uploading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.camera_alt, size: 14),
          label: Text('Search photos (${_photos.length}/4)'),
        ),
        const SizedBox(height: 8),
        Text('Optional details (shown unless you hide them)', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(controller: _dietary, decoration: const InputDecoration(labelText: 'Dietary preference (optional)', border: OutlineInputBorder())),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Show dietary preference on my profile', style: TextStyle(fontSize: 12)),
          value: _showDietary,
          onChanged: (v) => setState(() => _showDietary = v),
        ),
        TextField(controller: _religion, decoration: const InputDecoration(labelText: 'Religious background (optional)', border: OutlineInputBorder())),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Show religious background on my profile', style: TextStyle(fontSize: 12)),
          value: _showReligion,
          onChanged: (v) => setState(() => _showReligion = v),
        ),
        TextField(controller: _political, decoration: const InputDecoration(labelText: 'Political leaning (optional)', border: OutlineInputBorder())),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Show political leaning on my profile', style: TextStyle(fontSize: 12)),
          value: _showPolitical,
          onChanged: (v) => setState(() => _showPolitical = v),
        ),
        TextField(controller: _ethnicity, decoration: const InputDecoration(labelText: 'Ethnicity (optional)', border: OutlineInputBorder())),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Show ethnicity on my profile', style: TextStyle(fontSize: 12)),
          value: _showEthnicity,
          onChanged: (v) => setState(() => _showEthnicity = v),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Show age range on my profile', style: TextStyle(fontSize: 12)),
          subtitle: Text(_showAgeRange ? 'Your age range may be shown (never exact birthday).' : 'Your age range is hidden from others.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
          value: _showAgeRange,
          onChanged: (v) => setState(() => _showAgeRange = v),
        ),
        Row(
          children: [
            Text(
              'Visible to ',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            DropdownButton<String>(
              value: _visibility,
              underline: const SizedBox.shrink(),
              items: [
                for (final v in _visibilities)
                  DropdownMenuItem(
                    value: v,
                    child: Text(
                      v == 'buddies'
                          ? 'Buddies only'
                          : v[0].toUpperCase() + v.substring(1),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _visibility = v);
              },
            ),
            const SizedBox(width: 12),
            Text(
              'Incognito',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            Switch(
              value: _incognito,
              onChanged: (v) => setState(() => _incognito = v),
            ),
          ],
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show distance on my profile', style: TextStyle(fontSize: 13)),
          subtitle: Text(
            _showDistance
                ? 'Nearby users can see how far away you are (never your exact location).'
                : 'Your distance is hidden, but you can still appear in nearby results.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11),
          ),
          value: _showDistance,
          onChanged: (v) => setState(() => _showDistance = v),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saving ? null : () => _save(),
            child: Text(_saving ? 'Saving…' : 'Save search profile'),
          ),
        ),
      ],
    );
  }

  /// One discovery card. The body opens the full Find-a-Buddy profile; the
  /// card's own actions are message and like.
  Widget _buddyCard(BuddyNearbyState state, NearbyBuddy b) {
    final username = b.username;
    if (username.isEmpty) return const SizedBox.shrink();
    return BuddyDiscoveryCard(
      buddy: b,
      liking: state.liking.contains(username),
      onOpenProfile: () => context.push('/buddies/find/$username'),
      onMessage: () => _openMessage(username),
      onLike: () => _toggleLike(username),
    );
  }
}
