import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../providers/gym_provider.dart';
import '../../community/providers/community_provider.dart';
import '../../feed/providers/feed_provider.dart' show profileRepositoryProvider;
import '../../feed/screens/location_picker_screen.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/envelope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/gym.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../shared/widgets/input.dart';

class _VenueDraft {
  final name = TextEditingController();
  final address = TextEditingController();
  final city = TextEditingController();
  final country = TextEditingController();
  final latitude = TextEditingController();
  final longitude = TextEditingController();

  void dispose() {
    name.dispose();
    address.dispose();
    city.dispose();
    country.dispose();
    latitude.dispose();
    longitude.dispose();
  }

  bool get isEmpty =>
      name.text.trim().isEmpty &&
      address.text.trim().isEmpty &&
      city.text.trim().isEmpty &&
      country.text.trim().isEmpty;

  GymVenue toVenue() => GymVenue(
    name: name.text.trim(),
    address: address.text.trim(),
    city: city.text.trim(),
    country: country.text.trim(),
    latitude: double.tryParse(latitude.text.trim()),
    longitude: double.tryParse(longitude.text.trim()),
  );
}

class _ServiceDraft {
  final name = TextEditingController();
  final description = TextEditingController();
  final amountKes = TextEditingController();
  final artifactType = TextEditingController(text: 'dumbbell');
  final artifactCount = TextEditingController(text: '1');
  final durationMinutes = TextEditingController();
  bool priceInArtifacts = false;

  void dispose() {
    name.dispose();
    description.dispose();
    amountKes.dispose();
    artifactType.dispose();
    artifactCount.dispose();
    durationMinutes.dispose();
  }
}

class _PickOption {
  final String id;
  final String label;
  const _PickOption(this.id, this.label);
}

/// Multi-step gym creation wizard.
///
/// Steps (standard gym): Basics → Type & access → Location →
/// Services & team → Links & payment → Review. A buddy gym skips the
/// services/payment steps: it gets a member cap instead and its links step
/// carries no subscription/tier controls.
class CreateGymScreen extends ConsumerStatefulWidget {
  const CreateGymScreen({super.key});

  @override
  ConsumerState<CreateGymScreen> createState() => _CreateGymScreenState();
}

class _CreateGymScreenState extends ConsumerState<CreateGymScreen> {
  final _nameController = TextEditingController();
  final _handleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _memberLimitController = TextEditingController(text: '10');
  final _onlineCapController = TextEditingController();
  final _physicalCapController = TextEditingController();
  final _servingController = TextEditingController();
  final _pickupNameController = TextEditingController();
  final _coachSearchController = TextEditingController();
  final _communitySearchController = TextEditingController();

  String _accessType = 'public';
  String _subscriptionType = 'free';
  String _category = '';
  String _tier = 'regular';
  String _gymType = 'standard';
  bool _allowMemberPosts = true;
  bool _pickupStationApply = false;
  bool _isSubmitting = false;
  bool _handleAvailable = true;
  bool _dirty = false;
  String _stepId = 'basics';

  final List<_VenueDraft> _venues = [_VenueDraft()];
  final List<_ServiceDraft> _services = [];

  List<_PickOption> _coachResults = const [];
  final Map<String, String> _selectedCoaches = {};
  bool _searchingCoaches = false;

  List<_PickOption> _allCommunities = const [];
  List<_PickOption> _communityResults = const [];
  final Map<String, String> _selectedCommunities = {};
  bool _searchingCommunities = false;

  static const _tierHints = {
    'regular': 'Free tier',
    'midlevel': 'from KES 1,000/mo',
    'executive': 'from KES 5,000/mo',
  };

  bool get _isBuddy => _gymType == 'buddy';

  List<(String, String)> get _steps => _isBuddy
      ? const [
          ('basics', 'Basics'),
          ('type', 'Type & access'),
          ('location', 'Location'),
          ('links', 'Links & posting'),
          ('review', 'Review'),
        ]
      : const [
          ('basics', 'Basics'),
          ('type', 'Type & access'),
          ('location', 'Location'),
          ('services', 'Services & team'),
          ('links', 'Links & payment'),
          ('review', 'Review'),
        ];

  int get _stepIndex {
    final i = _steps.indexWhere((s) => s.$1 == _stepId);
    return i < 0 ? 0 : i;
  }

  bool get _isLastStep => _stepIndex >= _steps.length - 1;

  @override
  void dispose() {
    _nameController.dispose();
    _handleController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
    _memberLimitController.dispose();
    _onlineCapController.dispose();
    _physicalCapController.dispose();
    _servingController.dispose();
    _pickupNameController.dispose();
    _coachSearchController.dispose();
    _communitySearchController.dispose();
    for (final v in _venues) {
      v.dispose();
    }
    for (final s in _services) {
      s.dispose();
    }
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) _dirty = true;
  }

  void _checkHandle() async {
    final handle = _handleController.text.trim();
    if (handle.length < 3) return;
    try {
      final repo = ref.read(gymRepositoryProvider);
      final raw = await repo.checkHandle(handle);
      final data = raw['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() => _handleAvailable = data['available'] as bool? ?? false);
      }
    } catch (_) {}
  }

  Future<void> _confirmExit() async {
    if (!_dirty) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Discard this gym?'),
        content: const Text(
          'You have unsaved changes. Leaving now discards them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Discard',
              style: TextStyle(color: BuddyColors.red),
            ),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  void _next() {
    if (_stepId == 'basics' && _nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give your gym a name to continue.')),
      );
      return;
    }
    final next = _stepIndex + 1;
    if (next < _steps.length) setState(() => _stepId = _steps[next].$1);
  }

  void _back() {
    final prev = _stepIndex - 1;
    if (prev >= 0) setState(() => _stepId = _steps[prev].$1);
  }

  void _setGymType(String type) {
    setState(() {
      _gymType = type;
      _markDirty();
      // A step that no longer exists (services/payment for a buddy gym)
      // falls back to Location.
      if (type == 'buddy' && (_stepId == 'services')) {
        _stepId = 'location';
      }
    });
  }

  // ── People / community search ──────────────────────────────────────────

  Future<void> _searchCoaches() async {
    final q = _coachSearchController.text.trim();
    if (q.length < 2) return;
    setState(() => _searchingCoaches = true);
    try {
      final raw = await ref
          .read(profileRepositoryProvider)
          .searchProfiles(q, null, 1);
      final results = <_PickOption>[];
      for (final row in dataList(raw)) {
        final profile = row['profile'] is Map
            ? Map<String, dynamic>.from(row['profile'] as Map)
            : row;
        final username = '${profile['username'] ?? ''}'.trim();
        final rawId =
            profile['id'] ?? profile['user_id'] ?? profile['user'] ?? username;
        final id = '$rawId'.trim();
        if (id.isEmpty) continue;
        final label =
            '${profile['display_name'] ?? profile['name'] ?? username}'.trim();
        results.add(_PickOption(id, label.isEmpty ? username : label));
      }
      if (mounted) setState(() => _coachResults = results);
    } catch (_) {
      if (mounted) setState(() => _coachResults = const []);
    } finally {
      if (mounted) setState(() => _searchingCoaches = false);
    }
  }

  Future<void> _searchCommunities() async {
    setState(() => _searchingCommunities = true);
    try {
      if (_allCommunities.isEmpty) {
        final raw = await ref
            .read(communityRepositoryProvider)
            .getCommunities();
        final data = dataMap(raw) ?? const <String, dynamic>{};
        final options = <_PickOption>[];
        for (final key in const ['mine', 'discover']) {
          final rows = data[key];
          if (rows is! List) continue;
          for (final r in rows.whereType<Map>()) {
            final row = Map<String, dynamic>.from(r);
            final id = '${row['id'] ?? ''}'.trim();
            if (id.isEmpty || options.any((o) => o.id == id)) continue;
            final label = '${row['group_name'] ?? row['name'] ?? id}'.trim();
            options.add(_PickOption(id, label));
          }
        }
        _allCommunities = options;
      }
      _filterCommunities(_communitySearchController.text.trim());
    } catch (_) {
      if (mounted) setState(() => _communityResults = const []);
    } finally {
      if (mounted) setState(() => _searchingCommunities = false);
    }
  }

  void _filterCommunities(String query) {
    final q = query.toLowerCase();
    final results = q.isEmpty
        ? _allCommunities
        : _allCommunities
              .where((o) => o.label.toLowerCase().contains(q))
              .toList();
    if (mounted) setState(() => _communityResults = results);
  }

  // ── Venue location ─────────────────────────────────────────────────────

  Future<void> _pickVenueOnMap(_VenueDraft venue) async {
    final result = await Navigator.of(context).push<LocationResult>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _markDirty();
      venue.address.text = result.label;
      if (result.lat != null) venue.latitude.text = '${result.lat}';
      if (result.lng != null) venue.longitude.text = '${result.lng}';
    });
  }

  Future<void> _useCurrentLocation(_VenueDraft venue) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('permission denied');
      }
      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _markDirty();
        venue.latitude.text = '${pos.latitude}';
        venue.longitude.text = '${pos.longitude}';
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not get your current location.')),
        );
      }
    }
  }

  // ── Submit ─────────────────────────────────────────────────────────────

  CreateGymPayload _buildPayload() {
    final customCategory = _customCategoryController.text.trim();
    final venues = _venues
        .where((v) => !v.isEmpty)
        .map((v) => v.toVenue())
        .toList();
    final services = _isBuddy
        ? const <GymService>[]
        : _services.where((s) => s.name.text.trim().isNotEmpty).map((s) {
            final amount = double.tryParse(s.amountKes.text.trim());
            return GymService(
              name: s.name.text.trim(),
              description: s.description.text.trim(),
              priceArtifacts: s.priceInArtifacts
                  ? {
                      (s.artifactType.text.trim().isEmpty
                              ? 'dumbbell'
                              : s.artifactType.text.trim()):
                          int.tryParse(s.artifactCount.text.trim()) ?? 1,
                    }
                  : const <String, int>{},
              priceCurrency: s.priceInArtifacts ? null : 'KES',
              priceAmountMinor: s.priceInArtifacts || amount == null
                  ? null
                  : (amount * 100).round(),
              durationMinutes: int.tryParse(s.durationMinutes.text.trim()),
            );
          }).toList();
    return CreateGymPayload(
      name: _nameController.text.trim(),
      handle: _handleController.text.trim().isNotEmpty
          ? _handleController.text.trim()
          : _nameController.text.trim().toLowerCase().replaceAll(' ', '_'),
      description: _descriptionController.text.trim(),
      category: customCategory.isNotEmpty ? customCategory : _category,
      accessType: _accessType,
      subscriptionType: _isBuddy ? 'free' : _subscriptionType,
      tier: _isBuddy ? 'regular' : _tier,
      gymType: _gymType,
      memberLimit: _isBuddy
          ? (int.tryParse(_memberLimitController.text.trim()) ?? 10)
          : null,
      allowMemberPosts: _allowMemberPosts,
      onlineCapacity: int.tryParse(_onlineCapController.text) ?? 0,
      physicalCapacity: int.tryParse(_physicalCapController.text) ?? 0,
      currentlyServing: int.tryParse(_servingController.text) ?? 0,
      locationCity: venues.isNotEmpty ? venues.first.city : null,
      locationCountry: venues.isNotEmpty ? venues.first.country : null,
      venues: venues,
      services: services,
      pickupStation: GymPickupStationRequest(
        apply: _pickupStationApply,
        name: _pickupNameController.text.trim(),
      ),
      communityIds: _selectedCommunities.keys.toList(),
      coachUserIds: _isBuddy ? const [] : _selectedCoaches.keys.toList(),
    );
  }

  String get _effectiveHandle => _handleController.text.trim().isNotEmpty
      ? _handleController.text.trim()
      : _nameController.text.trim().toLowerCase().replaceAll(' ', '_');

  Future<void> _submit() async {
    if (_nameController.text.trim().isEmpty) return;
    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(gymRepositoryProvider);
      final raw = await repo.createGym(_buildPayload());
      ref.read(gymListProvider.notifier).loadGyms();
      if (!mounted) return;
      final data = raw is Map ? raw['data'] : null;
      final handle = data is Map
          ? '${data['handle'] ?? data['slug'] ?? ''}'.trim()
          : '';
      setState(() => _dirty = false);
      context.go('/gyms/${handle.isNotEmpty ? handle : _effectiveHandle}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage(
                e,
                fallback: 'Could not create this gym. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: MainAppBar(
          title: 'Create Gym',
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft),
            tooltip: 'Back',
            onPressed: _confirmExit,
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    value: (_stepIndex + 1) / _steps.length,
                    minHeight: 6,
                    backgroundColor: cs.surfaceContainerHighest,
                    valueColor: const AlwaysStoppedAnimation(BuddyColors.green),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Step ${_stepIndex + 1} of ${_steps.length}: ${_steps[_stepIndex].$2}',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildStep()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    if (_stepIndex > 0)
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('create-gym-back'),
                          onPressed: _isSubmitting ? null : _back,
                          child: const Text('Back'),
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        key: const Key('create-gym-next'),
                        onPressed: _isSubmitting
                            ? null
                            : (_isLastStep ? _submit : _next),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(_isLastStep ? 'Create gym' : 'Next'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_stepId) {
      case 'type':
        return _buildTypeStep();
      case 'location':
        return _buildLocationStep();
      case 'services':
        return _buildServicesStep();
      case 'links':
        return _buildLinksStep();
      case 'review':
        return _buildReviewStep();
      default:
        return _buildBasicsStep();
    }
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _buildBasicsStep() {
    final categoriesAsync = ref.watch(gymCategoriesProvider);
    return SingleChildScrollView(
      key: const Key('create-gym-step-basics'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BuddyInput(
            label: 'Gym name',
            controller: _nameController,
            hint: 'e.g. Iron Paradise',
            onChanged: (_) {
              _markDirty();
              setState(() {});
            },
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Handle',
            controller: _handleController,
            hint: 'e.g. iron-paradise',
            onChanged: (_) {
              _markDirty();
              setState(() {});
              _checkHandle();
            },
            suffixIcon: _handleController.text.length >= 3
                ? (_handleAvailable ? Icons.check_circle : Icons.cancel)
                : null,
          ),
          if (_handleController.text.length >= 3 && !_handleAvailable)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Handle taken',
                style: TextStyle(color: BuddyColors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Description',
            controller: _descriptionController,
            hint: 'Tell us about your gym',
            maxLines: 3,
            onChanged: (_) => _markDirty(),
          ),
          const SizedBox(height: 16),
          _sectionLabel('Category'),
          categoriesAsync.when(
            data: (categories) => Wrap(
              spacing: 8,
              runSpacing: 6,
              children: categories
                  .map(
                    (c) => ChoiceChip(
                      label: Text(c.displayName),
                      selected: _category == c.name,
                      onSelected: (_) => setState(() {
                        _category = c.name;
                        _markDirty();
                      }),
                      selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                      labelStyle: TextStyle(
                        color: _category == c.name
                            ? BuddyColors.green
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                  .toList(),
            ),
            loading: () => Text(
              'Loading categories...',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            error: (e, _) => Text(
              apiErrorMessage(e, fallback: 'Could not load categories.'),
              style: const TextStyle(color: BuddyColors.red),
            ),
          ),
          const SizedBox(height: 8),
          BuddyInput(
            label: 'Custom category (optional)',
            controller: _customCategoryController,
            hint: 'e.g. calisthenics — overrides the selection above',
            onChanged: (_) => _markDirty(),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeStep() {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      key: const Key('create-gym-step-type'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Gym type'),
          RadioGroup<String>(
            groupValue: _gymType,
            onChanged: (v) => _setGymType(v ?? 'standard'),
            child: const Column(
              children: [
                RadioListTile<String>(
                  key: Key('gym-type-standard'),
                  value: 'standard',
                  title: Text('Standard gym'),
                  subtitle: Text(
                    'A full gym with venues, services, coaches and payments.',
                  ),
                ),
                RadioListTile<String>(
                  key: Key('gym-type-buddy'),
                  value: 'buddy',
                  title: Text('Buddy Gym'),
                  subtitle: Text(
                    'A small private training group — capped members, no services or payments.',
                  ),
                ),
              ],
            ),
          ),
          if (_isBuddy) ...[
            const SizedBox(height: 12),
            BuddyInput(
              label: 'Member cap',
              controller: _memberLimitController,
              hint: '10',
              keyboardType: TextInputType.number,
              onChanged: (_) => _markDirty(),
            ),
            const SizedBox(height: 4),
            Text(
              'Buddy Gyms hold at most this many members (default 10).',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          _sectionLabel('Access'),
          SegmentedButton<String>(
            key: const Key('gym-access-segmented'),
            segments: const [
              ButtonSegment(value: 'public', label: Text('Public')),
              ButtonSegment(value: 'private', label: Text('Private')),
              ButtonSegment(value: 'secret', label: Text('Secret')),
            ],
            selected: {_accessType},
            onSelectionChanged: (selection) => setState(() {
              _accessType = selection.first;
              _allowMemberPosts = _accessType == 'public';
              _markDirty();
            }),
          ),
          if (!_isBuddy) ...[
            const SizedBox(height: 16),
            _sectionLabel('Capacity'),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: BuddyInput(
                    label: 'Online seats',
                    controller: _onlineCapController,
                    hint: '0 = unspecified',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _markDirty(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BuddyInput(
                    label: 'Physical seats',
                    controller: _physicalCapController,
                    hint: '0 = unspecified',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _markDirty(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BuddyInput(
                    label: 'Already serving',
                    controller: _servingController,
                    hint: 'e.g. 40',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _markDirty(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return SingleChildScrollView(
      key: const Key('create-gym-step-location'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Venues'),
          Text(
            'Add every place this gym trains at. A venue links this gym to pickup and nearby discovery.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _venues.length; i++) ...[
            _venueCard(_venues[i], i),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _venues.add(_VenueDraft());
              _markDirty();
            }),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('Add venue'),
          ),
        ],
      ),
    );
  }

  Widget _venueCard(_VenueDraft venue, int index) {
    final cs = Theme.of(context).colorScheme;
    void changed(_) => _markDirty();
    return Container(
      padding: const EdgeInsets.all(12),
      // No fill colour on the decoration: a coloured DecoratedBox hides
      // ListTile ink inside cards (debug assertion).
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Venue ${index + 1}',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_venues.length > 1)
                IconButton(
                  icon: const Icon(LucideIcons.trash2, size: 18),
                  tooltip: 'Remove venue',
                  onPressed: () => setState(() {
                    venue.dispose();
                    _venues.removeAt(index);
                    _markDirty();
                  }),
                ),
            ],
          ),
          BuddyInput(
            label: 'Venue name',
            controller: venue.name,
            hint: 'e.g. Main hall',
            onChanged: changed,
          ),
          const SizedBox(height: 10),
          BuddyInput(
            label: 'Address',
            controller: venue.address,
            hint: 'Street address',
            onChanged: changed,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BuddyInput(
                  label: 'City',
                  controller: venue.city,
                  onChanged: changed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyInput(
                  label: 'Country',
                  controller: venue.country,
                  onChanged: changed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BuddyInput(
                  label: 'Latitude',
                  controller: venue.latitude,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  onChanged: changed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyInput(
                  label: 'Longitude',
                  controller: venue.longitude,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  onChanged: changed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickVenueOnMap(venue),
                icon: const Icon(LucideIcons.mapPin, size: 16),
                label: const Text('Pick on map'),
              ),
              OutlinedButton.icon(
                onPressed: () => _useCurrentLocation(venue),
                icon: const Icon(LucideIcons.locate, size: 16),
                label: const Text('Use current location'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServicesStep() {
    return SingleChildScrollView(
      key: const Key('create-gym-step-services'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Services'),
          Text(
            'Offer paid sessions or classes. Price them in KES or in Buddy artifacts.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _services.length; i++) ...[
            _serviceCard(_services[i], i),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _services.add(_ServiceDraft());
              _markDirty();
            }),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('Add service'),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Coaches'),
          Text(
            'Search for people to invite as coaches on this gym.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: BuddyInput(
                  label: 'Search people',
                  controller: _coachSearchController,
                  hint: 'Name or @username',
                  onChanged: (_) => _markDirty(),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: IconButton(
                  key: const Key('coach-search-button'),
                  icon: _searchingCoaches
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.search),
                  onPressed: _searchingCoaches ? null : _searchCoaches,
                ),
              ),
            ],
          ),
          if (_selectedCoaches.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _selectedCoaches.entries
                  .map(
                    (e) => Chip(
                      label: Text(e.value),
                      onDeleted: () =>
                          setState(() => _selectedCoaches.remove(e.key)),
                    ),
                  )
                  .toList(),
            ),
          ],
          for (final option in _coachResults)
            CheckboxListTile(
              value: _selectedCoaches.containsKey(option.id),
              title: Text(option.label),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (_) => setState(() {
                if (_selectedCoaches.containsKey(option.id)) {
                  _selectedCoaches.remove(option.id);
                } else {
                  _selectedCoaches[option.id] = option.label;
                }
                _markDirty();
              }),
            ),
        ],
      ),
    );
  }

  Widget _serviceCard(_ServiceDraft service, int index) {
    final cs = Theme.of(context).colorScheme;
    void changed(_) => _markDirty();
    return Container(
      padding: const EdgeInsets.all(12),
      // No fill colour on the decoration: a coloured DecoratedBox hides
      // ListTile ink inside cards (debug assertion).
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Service ${index + 1}',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.trash2, size: 18),
                tooltip: 'Remove service',
                onPressed: () => setState(() {
                  service.dispose();
                  _services.removeAt(index);
                  _markDirty();
                }),
              ),
            ],
          ),
          BuddyInput(
            label: 'Service name',
            controller: service.name,
            hint: 'e.g. Personal training',
            onChanged: changed,
          ),
          const SizedBox(height: 10),
          BuddyInput(
            label: 'Description',
            controller: service.description,
            maxLines: 2,
            onChanged: changed,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Price in artifacts'),
            subtitle: const Text('Off prices this service in KES'),
            value: service.priceInArtifacts,
            onChanged: (v) => setState(() {
              service.priceInArtifacts = v;
              _markDirty();
            }),
          ),
          if (!service.priceInArtifacts)
            BuddyInput(
              label: 'Price (KES)',
              controller: service.amountKes,
              hint: 'e.g. 1500',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: changed,
            )
          else
            Row(
              children: [
                Expanded(
                  child: BuddyInput(
                    label: 'Artifact type',
                    controller: service.artifactType,
                    hint: 'dumbbell',
                    onChanged: changed,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BuddyInput(
                    label: 'Artifact count',
                    controller: service.artifactCount,
                    keyboardType: TextInputType.number,
                    onChanged: changed,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          BuddyInput(
            label: 'Duration (minutes)',
            controller: service.durationMinutes,
            keyboardType: TextInputType.number,
            onChanged: changed,
          ),
        ],
      ),
    );
  }

  Widget _buildLinksStep() {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      key: const Key('create-gym-step-links'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Pickup station'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('This gym is a pickup station'),
            subtitle: const Text('Members can collect marketplace orders here'),
            value: _pickupStationApply,
            onChanged: (v) => setState(() {
              _pickupStationApply = v;
              _markDirty();
            }),
          ),
          if (_pickupStationApply)
            BuddyInput(
              label: 'Pickup station name',
              controller: _pickupNameController,
              hint: 'e.g. Iron Paradise front desk',
              onChanged: (_) => _markDirty(),
            ),
          const SizedBox(height: 16),
          _sectionLabel('Communities'),
          Text(
            'Link communities that train at this gym.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: BuddyInput(
                  label: 'Search communities',
                  controller: _communitySearchController,
                  hint: 'Community name',
                  onChanged: (v) {
                    _markDirty();
                    if (_allCommunities.isNotEmpty) _filterCommunities(v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: IconButton(
                  key: const Key('community-search-button'),
                  icon: _searchingCommunities
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.search),
                  onPressed: _searchingCommunities ? null : _searchCommunities,
                ),
              ),
            ],
          ),
          if (_selectedCommunities.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _selectedCommunities.entries
                  .map(
                    (e) => Chip(
                      label: Text(e.value),
                      onDeleted: () =>
                          setState(() => _selectedCommunities.remove(e.key)),
                    ),
                  )
                  .toList(),
            ),
          ],
          for (final option in _communityResults)
            CheckboxListTile(
              value: _selectedCommunities.containsKey(option.id),
              title: Text(option.label),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (_) => setState(() {
                if (_selectedCommunities.containsKey(option.id)) {
                  _selectedCommunities.remove(option.id);
                } else {
                  _selectedCommunities[option.id] = option.label;
                }
                _markDirty();
              }),
            ),
          if (!_isBuddy) ...[
            const SizedBox(height: 16),
            _sectionLabel('Subscription type'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ['free', 'members_free', 'paid', 'tiered'].map((t) {
                final active = _subscriptionType == t;
                return ChoiceChip(
                  label: Text(
                    t.replaceAll('_', ' '),
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: active,
                  onSelected: (_) => setState(() {
                    _subscriptionType = t;
                    _markDirty();
                  }),
                  selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    color: active ? BuddyColors.green : cs.onSurfaceVariant,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _sectionLabel('Tier'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ['regular', 'midlevel', 'executive'].map((t) {
                final active = _tier == t;
                return ChoiceChip(
                  label: Text(
                    '${t[0].toUpperCase()}${t.substring(1)} · ${_tierHints[t]}',
                  ),
                  selected: active,
                  onSelected: (_) => setState(() {
                    _tier = t;
                    _markDirty();
                  }),
                  selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    color: active ? BuddyColors.green : cs.onSurfaceVariant,
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Members can post to the gym feed'),
            subtitle: const Text(
              'Active members can publish posts to this gym.',
            ),
            value: _allowMemberPosts,
            onChanged: (v) => setState(() {
              _allowMemberPosts = v;
              _markDirty();
            }),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(String title, List<String> lines) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Text(
              line,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
        ],
      ),
    );
  }

  Widget _buildReviewStep() {
    final cs = Theme.of(context).colorScheme;
    final payload = _buildPayload();
    final category = _customCategoryController.text.trim().isNotEmpty
        ? _customCategoryController.text.trim()
        : _category;
    final firstVenue = payload.venues.isNotEmpty ? payload.venues.first : null;
    return SingleChildScrollView(
      key: const Key('create-gym-step-review'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _summaryCard('Basics', [
            payload.name,
            '@${payload.handle}',
            if (payload.description?.isNotEmpty ?? false) payload.description!,
            if (category.isNotEmpty) 'Category: $category',
          ]),
          _summaryCard('Type & access', [
            _isBuddy
                ? 'Buddy Gym · cap ${payload.memberLimit ?? 10}'
                : 'Standard gym',
            'Access: ${payload.accessType}',
            'Members can post: ${payload.allowMemberPosts ? 'yes' : 'no'}',
          ]),
          _summaryCard('Location', [
            if (payload.venues.isEmpty) 'No venues yet',
            for (final v in payload.venues)
              [
                v.name,
                v.address,
                v.city,
                v.country,
              ].where((s) => s.isNotEmpty).join(', '),
          ]),
          if (!_isBuddy)
            _summaryCard('Services & team', [
              if (payload.services.isEmpty) 'No services yet',
              for (final s in payload.services)
                s.priceCurrency == 'KES'
                    ? '${s.name} · KES ${((s.priceAmountMinor ?? 0) / 100).toStringAsFixed(2)}'
                    : '${s.name} · ${s.priceArtifacts.entries.map((e) => '${e.value} ${e.key}').join(', ')}',
              if (payload.coachUserIds.isNotEmpty)
                '${payload.coachUserIds.length} coach(es) invited',
            ]),
          _summaryCard(_isBuddy ? 'Links & posting' : 'Links & payment', [
            'Pickup station: ${payload.pickupStation?.apply == true ? (payload.pickupStation!.name.isEmpty ? 'yes' : payload.pickupStation!.name) : 'no'}',
            if (payload.communityIds.isNotEmpty)
              '${payload.communityIds.length} community(ies) linked',
            if (!_isBuddy) ...[
              'Subscription: ${payload.subscriptionType.replaceAll('_', ' ')}',
              'Tier: ${payload.tier} (${_tierHints[payload.tier] ?? ''})',
            ],
          ]),
          _sectionLabel('Public preview'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: cs.surfaceContainerHighest,
                  child: Icon(LucideIcons.dumbbell, color: cs.onSurfaceVariant),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payload.name.isEmpty ? 'Your gym' : payload.name,
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '@$_effectiveHandle',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '0 members',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      if ((payload.description ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            payload.description!,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      if (firstVenue != null &&
                          (firstVenue.city.isNotEmpty ||
                              firstVenue.country.isNotEmpty))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            [
                              firstVenue.city,
                              firstVenue.country,
                            ].where((s) => s.isNotEmpty).join(', '),
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
