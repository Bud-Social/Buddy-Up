import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/verification.dart';
import '../../gym/providers/gym_provider.dart' show gymRepositoryProvider;
import '../../../shared/widgets/button.dart';
import '../../../shared/widgets/input.dart' show BuddyInput;
import '../../../shared/navigation/main_header.dart';
import '../providers/verification_provider.dart';

/// `POST /api/v1/verification/category-applications/` — apply for an elevated
/// role.
///
/// **This is where the "I am a trainer / practitioner" choice moved to.**
/// `RegisterSerializer.validate_role` now refuses anything but `"user"` and
/// points at this path, because a professional role used to be self-declared at
/// sign-up: `POST /auth/register/ {"role": "trainer"}` produced a trainer, and
/// `IsVerifiedTrainer` — which checks the role and nothing else — then treated
/// them as one.
///
/// **Two people still decide.** This POST only *files* the application. It
/// stamps `status='submitted'` and puts it in front of a reviewer, and a
/// reviewer filing a decision only queues it — `Profile.role` is written when a
/// second member of staff approves. The form says so on the button rather than
/// leaving the applicant to assume they are a trainer on the way out.
///
/// **Incomplete applications are refused at the door.** The server checks
/// [kCategoryRequiredFields] per category and rejects with a per-field 400; this
/// form applies the same rules locally so an applicant missing their credential
/// number finds out before a reviewer spends time on it. Supporting evidence is
/// mandatory for every category — a credential number with no document behind
/// it is not reviewable.
class CategoryApplicationScreen extends ConsumerStatefulWidget {
  const CategoryApplicationScreen({super.key});

  @override
  ConsumerState<CategoryApplicationScreen> createState() =>
      _CategoryApplicationScreenState();
}

class _CategoryApplicationScreenState
    extends ConsumerState<CategoryApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _credentialTitle = TextEditingController();
  final _credentialIssuer = TextEditingController();
  final _credentialId = TextEditingController();
  final _gymHandle = TextEditingController();
  final _gymSearch = TextEditingController();
  final _notes = TextEditingController();

  String _category = 'trainer';
  String _scope = '';
  DateTime? _issuedDate;
  final Set<String> _selectedDocumentIds = {};
  bool _busy = false;
  bool _filed = false;
  String? _error;
  String? _notice;

  /// Gym picked from search suggestions; its handle is what gets filed.
  ({String handle, String name})? _selectedGym;
  List<({String handle, String name})> _gymSuggestions = const [];
  bool _gymSearching = false;
  Timer? _gymDebounce;

  @override
  void dispose() {
    _gymDebounce?.cancel();
    _credentialTitle.dispose();
    _credentialIssuer.dispose();
    _credentialId.dispose();
    _gymHandle.dispose();
    _gymSearch.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Search existing gyms via the same repository the gym browser uses
  /// (`GymRepository.getGyms(query:)`), reduced to handle+name rows.
  Future<void> _searchGyms(String query) async {
    final q = query.trim();
    if (q.length < 2) {
      if (mounted) {
        setState(() {
          _gymSuggestions = const [];
          _gymSearching = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _gymSearching = true);
    try {
      final raw = await ref
          .read(gymRepositoryProvider)
          .getGyms(query: q);
      if (!mounted) return;
      setState(() {
        _gymSearching = false;
        _gymSuggestions = _parseGymRows(raw);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gymSearching = false;
        _gymSuggestions = const [];
      });
    }
  }

  static List<({String handle, String name})> _parseGymRows(dynamic raw) {
    dynamic data = raw;
    if (raw is Map) data = raw['data'] ?? raw['results'] ?? raw;
    if (data is! List) return const [];
    final out = <({String handle, String name})>[];
    for (final row in data) {
      if (row is! Map) continue;
      final handle = '${row['handle'] ?? row['slug'] ?? ''}'.trim();
      if (handle.isEmpty) continue;
      final name = '${row['name'] ?? ''}'.trim();
      out.add((handle: handle, name: name.isEmpty ? handle : name));
    }
    return out;
  }

  void _onGymSearchChanged(String value) {
    _gymDebounce?.cancel();
    _gymDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _searchGyms(value),
    );
  }

  void _selectGym(({String handle, String name}) gym) {
    setState(() {
      _selectedGym = gym;
      _gymHandle.text = gym.handle;
      _gymSuggestions = const [];
      _error = null;
    });
  }

  void _clearGym() {
    setState(() {
      _selectedGym = null;
      _gymHandle.clear();
      _gymSearch.clear();
      _gymSuggestions = const [];
    });
  }

  /// The credential fields this category must carry, per
  /// `REQUIRED_FIELDS_BY_TYPE`.
  List<String> get _required =>
      kCategoryRequiredFields[_category] ?? const <String>[];

  bool get _requiresGym => kCategoryRequiresGym.contains(_category);

  bool get _hasDocuments => _selectedDocumentIds.isNotEmpty;

  /// Client-side gate mirroring `CategoryApplicationSerializer.validate`.
  ///
  /// Returns null when the application is complete enough to send, and the
  /// blocking sentence otherwise.
  String? get _blocking {
    if (_required.contains('credential_title') &&
        _credentialTitle.text.trim().isEmpty) {
      return 'A credential title is required to apply for $_category.';
    }
    if (_required.contains('credential_issuer') &&
        _credentialIssuer.text.trim().isEmpty) {
      return 'A credential issuer is required to apply for $_category.';
    }
    if (_required.contains('credential_id') &&
        _credentialId.text.trim().isEmpty) {
      return 'A credential number is required to apply for $_category.';
    }
    if (_required.contains('issued_date') && _issuedDate == null) {
      return 'The date the credential was issued is required to apply for '
          '$_category.';
    }
    if (_required.contains('scope_of_practice') && _scope.isEmpty) {
      return 'A scope of practice is required to apply for $_category.';
    }
    if (_requiresGym && _selectedGym == null) {
      return 'Pick the gym you are applying to run from the search list — '
          'required for gym owner.';
    }
    if (!_hasDocuments) {
      return 'Supporting evidence is required for every category. Upload the '
          'document first, then select it below.';
    }
    return null;
  }

  Future<void> _pickIssuedDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 1),
      firstDate: DateTime(now.year - 40),
      lastDate: now,
    );
    if (picked != null) setState(() => _issuedDate = picked);
  }

  Future<void> _submit() async {
    if (_filed || _busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final blocked = _blocking;
    if (blocked != null) {
      setState(() => _error = blocked);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await ref.read(verificationRepositoryProvider).createCategoryApplication({
        'category': _category,
        if (_credentialTitle.text.trim().isNotEmpty)
          'credential_title': _credentialTitle.text.trim(),
        if (_credentialIssuer.text.trim().isNotEmpty)
          'credential_issuer': _credentialIssuer.text.trim(),
        if (_credentialId.text.trim().isNotEmpty)
          'credential_id': _credentialId.text.trim(),
        if (_issuedDate != null) 'issued_date': _isoDate(_issuedDate!),
        if (_scope.isNotEmpty) 'scope_of_practice': _scope,
        if (_selectedGym != null) 'gym_handle': _selectedGym!.handle,
        'document_ids': _selectedDocumentIds.toList(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      });
      ref.invalidate(myApplicationsProvider);
      if (!mounted) return;
      // Filed: lock the form against resubmission, go back to the hub
      // tracker and say so there (the messenger outlives this route).
      final messenger = ScaffoldMessenger.of(context);
      setState(() {
        _busy = false;
        _filed = true;
        _notice = 'Application filed. It is now in front of a reviewer, and a '
            'second member of staff has to approve it before anything changes '
            'on your account. Track it under My applications.';
      });
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
        messenger.showSnackBar(
          const SnackBar(content: Text('Application filed — track it below')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = apiErrorMessage(
          e,
          fallback: 'Could not file the application.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final documents = ref.watch(attachableDocumentsProvider);
    final requirement = ref
        .watch(verificationRequirementsProvider)
        .maybeWhen(
          data: (rows) =>
              rows.where((r) => r.category == _category).firstOrNull,
          orElse: () => null,
        );

    return Scaffold(
      appBar: const MainAppBar(title: 'Apply for a role'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _Intro(),
            const SizedBox(height: 16),
            Text(
              'Category',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final choice in kCategoryApplicationChoices)
                  ChoiceChip(
                    label: Text(
                      choice.label,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _category == choice.value,
                    onSelected: (_) => setState(() {
                      _category = choice.value;
                      _error = null;
                    }),
                    selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: _category == choice.value
                          ? BuddyColors.green
                          : Theme.of(context)
                              .colorScheme
                              .outline
                              .withValues(alpha: 0.3),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _RequirementsAccordion(category: _category, requirement: requirement),
            const SizedBox(height: 18),
            BuddyInput(
              controller: _credentialTitle,
              label: 'Credential title',
              hint: 'e.g. NASM Personal Trainer, Registered Physiotherapist',
              validator: _required.contains('credential_title')
                  ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                  : null,
            ),
            const SizedBox(height: 14),
            BuddyInput(
              controller: _credentialIssuer,
              label: 'Credential issuer',
              hint: 'e.g. National Academy of Sports Medicine',
              validator: _required.contains('credential_issuer')
                  ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                  : null,
            ),
            const SizedBox(height: 14),
            BuddyInput(
              controller: _credentialId,
              label: 'Credential number',
              hint: 'The number printed on the certificate',
              validator: _required.contains('credential_id')
                  ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                  : null,
            ),
            const SizedBox(height: 14),
            if (_required.contains('issued_date')) ...[
              const BuddyInput(
                label: 'Issued on',
                hint: 'Tap the field below to pick a date',
                enabled: false,
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _pickIssuedDate,
                icon: const Icon(Icons.event_outlined, size: 16),
                label: Text(
                  _issuedDate == null ? 'Pick the issue date' : _isoDate(_issuedDate!),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (_required.contains('scope_of_practice')) ...[
              Text(
                'Scope of practice',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final choice in kScopeOfPracticeChoices)
                    ChoiceChip(
                      label: Text(choice.label, style: const TextStyle(fontSize: 11)),
                      selected: _scope == choice.value,
                      onSelected: (_) => setState(() => _scope = choice.value),
                      selectedColor: BuddyColors.green.withValues(alpha: 0.2),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (_requiresGym) ...[
              Text(
                'Gym',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              if (_selectedGym != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: const Icon(Icons.fitness_center, size: 16),
                    label: Text(
                      '${_selectedGym!.name} (@${_selectedGym!.handle})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onDeleted: _busy || _filed ? null : _clearGym,
                  ),
                )
              else ...[
                TextField(
                  controller: _gymSearch,
                  enabled: !_busy && !_filed,
                  onChanged: _onGymSearchChanged,
                  decoration: InputDecoration(
                    labelText: 'Search for your gym',
                    hintText: 'Start typing the gym name…',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _gymSearching
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (_gymSuggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outline.withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final gym in _gymSuggestions)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.fitness_center, size: 18),
                            title: Text(gym.name, style: const TextStyle(fontSize: 13)),
                            subtitle: Text(
                              '@${gym.handle}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onTap: () => _selectGym(gym),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Pick your gym from the list — the application is filed '
                  'against its handle, so a typo can\'t strand it.',
                  style: TextStyle(fontSize: 11, height: 1.4),
                ),
              ],
              const SizedBox(height: 14),
            ],
            Text(
              'Supporting evidence',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Select the credential document you already uploaded. The server '
              're-checks that each id belongs to you.',
              style: TextStyle(fontSize: 11, height: 1.35),
            ),
            const SizedBox(height: 8),
            ...documents.when(
              loading: () => const [
                Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ],
              error: (e, _) => [
                Text(
                  apiErrorMessage(e, fallback: 'Could not load your documents.'),
                  style: const TextStyle(fontSize: 11, color: BuddyColors.red),
                ),
              ],
              data: (docs) => [
                if (docs.isEmpty)
                  const Text(
                    'You have no undecided documents on file. Upload one on '
                    'the Verification screen first — an application without '
                    'evidence is refused by the server.',
                    style: TextStyle(fontSize: 11, height: 1.4),
                  )
                else
                  for (final document in docs)
                    CheckboxListTile(
                      value: _selectedDocumentIds.contains(document.id),
                      onChanged: (value) => setState(() {
                        if (value ?? false) {
                          _selectedDocumentIds.add(document.id);
                        } else {
                          _selectedDocumentIds.remove(document.id);
                        }
                      }),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        document.typeLabel,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        '${document.status} · uploaded ${_shortDateTime(document.createdAt)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 10),
            BuddyInput(
              controller: _notes,
              label: 'Anything else the reviewer should know (optional)',
              hint: 'Experience, specialisms, coverage…',
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              _Banner(
                message: _error!,
                colour: BuddyColors.red,
              ),
              const SizedBox(height: 12),
            ],
            if (_notice != null) ...[
              _Banner(
                message: _notice!,
                colour: BuddyColors.green,
              ),
              const SizedBox(height: 12),
            ],
            const _TwoPersonNote(),
            const SizedBox(height: 12),
            BuddyButton(
              label: _filed ? 'Application filed' : 'File application',
              fullWidth: true,
              isLoading: _busy,
              onPressed: _busy || _filed ? null : _submit,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _shortDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    return iso.replaceFirst('T', ' ').split('.').first.split('+').first;
  }
}

/// "Why we ask for this" accordion: the server's per-role requirement copy
/// (`GET /verification/requirements/`) when available, with local fallbacks
/// (`kCategoryRequiredFields` + a const document list) otherwise.
class _RequirementsAccordion extends StatelessWidget {
  final String category;
  final VerificationRequirement? requirement;

  const _RequirementsAccordion({required this.category, this.requirement});

  static const _fallbackDocs = <String, List<String>>{
    'trainer': ['Certificate', 'Professional licence', 'ID document'],
    'practitioner': ['Certificate', 'Professional licence', 'ID document'],
    'gym_owner': ['Professional licence', 'ID document'],
    'shop_owner': ['Professional licence', 'ID document'],
    'delivery_partner': ['Professional licence', 'ID document'],
  };

  @override
  Widget build(BuildContext context) {
    final req = requirement;
    final cs = Theme.of(context).colorScheme;
    final why =
        (req?.why.trim().isNotEmpty ?? false)
        ? req!.why
        : 'We check every $category application the same way: the '
              'credential details below plus supporting evidence a reviewer '
              'can open. Two members of staff have to agree before your '
              'role changes.';
    final docs = (req?.requiredDocuments ?? const <VerificationRequiredDocument>[])
        .isNotEmpty
        ? req!.requiredDocuments
            .map((d) => d.help.isNotEmpty ? '${d.label} — ${d.help}' : d.label)
            .toList()
        : (_fallbackDocs[category] ?? const ['Certificate']);
    final fields = (req?.requiredFields ?? const <VerificationRequiredField>[])
        .isNotEmpty
        ? req!.requiredFields
              .map((f) => f.label.isNotEmpty ? f.label : f.field)
              .toList()
        : (kCategoryRequiredFields[category] ??
              const <String>[])
            .map((f) => f.replaceAll('_', ' '))
            .toList();
    TextStyle sectionStyle() =>
        TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurface);
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outline.withValues(alpha: 0.2)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: const Text(
            'Why we ask for this',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                why,
                style: TextStyle(fontSize: 12, height: 1.45, color: cs.onSurface),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Required documents', style: sectionStyle()),
            ),
            const SizedBox(height: 4),
            for (final doc in docs)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('• $doc', style: const TextStyle(fontSize: 12, height: 1.4)),
              ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Required information', style: sectionStyle()),
            ),
            const SizedBox(height: 4),
            for (final field in fields)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('• $field', style: const TextStyle(fontSize: 12, height: 1.4)),
              ),
            if ((req?.reviewSteps ?? const []).isNotEmpty) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('What happens next', style: sectionStyle()),
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < req!.reviewSteps.length; i++)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${i + 1}. ${req.reviewSteps[i]}',
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BuddyColors.gold.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BuddyColors.gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: BuddyColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Roles are granted by review, not chosen at sign-up',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Registration no longer accepts an elevated role, so this form is '
            'the only route to trainer, practitioner, gym owner, shop owner or '
            'delivery partner. Filing an application does not make you one.',
            style: TextStyle(
              fontSize: 11,
              height: 1.45,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// The two-person rule, stated on the form rather than discovered afterwards.
class _TwoPersonNote extends StatelessWidget {
  const _TwoPersonNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.group_outlined, size: 15, color: BuddyColors.green),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'A decision needs two people. One member of staff reviews and '
              'sends it for a decision; a different member of staff approves or '
              'rejects. Neither can be you, and neither can be the same person '
              'as the other.',
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String message;
  final Color colour;

  const _Banner({required this.message, required this.colour});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colour.withValues(alpha: 0.3)),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 12, color: colour, height: 1.45),
      ),
    );
  }
}
