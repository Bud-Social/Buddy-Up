import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../core/auth/auth_provider.dart';
import '../providers/settings_providers.dart';
import '../../../data/models/guardian.dart';
import '../../../shared/widgets/button.dart';
import '../../../shared/widgets/input.dart';

/// Family: guardians manage linked teens (invite, dashboard, permissions,
/// unlink); teens see guardian links and pending invites.
class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> {
  final _teenEmailCtrl = TextEditingController();
  final _teenNameCtrl = TextEditingController();
  DateTime? _teenDob;
  bool _isInviting = false;
  bool _isLoading = true;
  List<GuardianLink> _asGuardian = [];
  List<GuardianLink> _asTeen = [];
  List<GuardianDashboardEntry> _dashboard = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _teenEmailCtrl.dispose();
    _teenNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(settingsGuardianRepoProvider);
      final rawLinks = await repo.getLinks();
      final linksMap = _payload(rawLinks);
      List<GuardianLink> parseList(dynamic raw) => raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(GuardianLink.fromJson)
                .toList()
          : <GuardianLink>[];
      _asGuardian = parseList(linksMap?['as_guardian']);
      _asTeen = parseList(linksMap?['as_teen']);
      if (ref.read(authProvider).user?.isAdult == true) {
        final rawDash = await repo.getGuardianDashboard();
        _dashboard = extractDataList(rawDash)
            .whereType<Map<String, dynamic>>()
            .map(GuardianDashboardEntry.fromJson)
            .toList();
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic>? _payload(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final data = raw['data'];
      if (data is Map<String, dynamic>) return data;
      return raw;
    }
    return null;
  }

  Future<void> _inviteTeen() async {
    final email = _teenEmailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid email for your teen')),
      );
      return;
    }
    setState(() => _isInviting = true);
    try {
      final repo = ref.read(settingsGuardianRepoProvider);
      await repo.inviteTeen(<String, dynamic>{
        'teen_email': email,
        if (_teenNameCtrl.text.trim().isNotEmpty)
          'teen_name': _teenNameCtrl.text.trim(),
        if (_teenDob != null)
          'teen_dob':
              '${_teenDob!.year.toString().padLeft(4, '0')}-${_teenDob!.month.toString().padLeft(2, '0')}-${_teenDob!.day.toString().padLeft(2, '0')}',
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Invite sent to $email')));
        _teenEmailCtrl.clear();
        _teenNameCtrl.clear();
        setState(() => _teenDob = null);
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isInviting = false);
    }
  }

  Future<void> _pickTeenDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 16),
      firstDate: DateTime(now.year - 19),
      lastDate: now,
    );
    if (picked != null) setState(() => _teenDob = picked);
  }

  Future<void> _acceptLink(GuardianLink link) async {
    try {
      await ref.read(settingsGuardianRepoProvider).acceptLink(link.id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _declineLink(GuardianLink link) async {
    try {
      await ref.read(settingsGuardianRepoProvider).deleteLink(link.id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _togglePermission(
    GuardianLink link,
    String key,
    bool value,
  ) async {
    try {
      await ref.read(settingsGuardianRepoProvider).updatePermissions(link.id, {
        key: value,
      });
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdult = ref.watch(authProvider).user?.isAdult == true;
    return Scaffold(
      appBar: const MainAppBar(title: 'Family'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Could not load: $_error',
                        style: const TextStyle(
                          color: BuddyColors.red,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  if (isAdult) ...[
                    _inviteCard(),
                    const SizedBox(height: 16),
                    ..._dashboard.map(_dashboardCard),
                    const SizedBox(height: 8),
                    ..._asGuardian.map(_guardianLinkCard),
                    if (_asGuardian.isEmpty && _dashboard.isEmpty)
                      Text(
                        'No linked teens yet. Send an invite to get started.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                  ] else ...[
                    const Text(
                      'Guardian Links',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._asTeen.map(_teenLinkCard),
                    if (_asTeen.isEmpty)
                      Text(
                        'No guardians linked yet. We\'ve emailed your parent or guardian with instructions — once they invite you, accept the request here.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _inviteCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Link a kid's account",
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Invite your teen by email to link their account to yours as a guardian.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Teen Email',
            controller: _teenEmailCtrl,
            hint: 'teen@email.com',
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 8),
          BuddyInput(label: 'Teen Name (optional)', controller: _teenNameCtrl),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Date of birth (optional)',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _pickTeenDob,
                child: Text(
                  _teenDob == null
                      ? 'Pick date'
                      : '${_teenDob!.year}-${_teenDob!.month.toString().padLeft(2, '0')}-${_teenDob!.day.toString().padLeft(2, '0')}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BuddyButton(
            label: "Link kid's account",
            isLoading: _isInviting,
            icon: Icons.family_restroom,
            fullWidth: true,
            onPressed: _inviteTeen,
          ),
        ],
      ),
    );
  }

  Widget _dashboardCard(GuardianDashboardEntry entry) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: BuddyColors.green.withValues(alpha: 0.2),
                backgroundImage: entry.teen.avatarUrl.isNotEmpty
                    ? NetworkImage(entry.teen.avatarUrl)
                    : null,
                child: entry.teen.avatarUrl.isEmpty
                    ? Text(
                        entry.teen.displayName.isNotEmpty
                            ? entry.teen.displayName[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: buddyGreenText(context),
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.teen.displayName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Account age: ${entry.accountAgeDays} days · '
            'Last active: ${entry.lastActive.isEmpty ? '—' : entry.lastActive}\n'
            'Posts (7d): ${entry.postsLast7d} · Workouts (7d): ${entry.workoutsLast7d} · '
            'Upcoming sessions: ${entry.upcomingSessions}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Color _verificationColor(Map<String, dynamic> verification) {
    switch (verification['status']) {
      case 'approved':
        return BuddyColors.green;
      case 'rejected':
        return BuddyColors.red;
      default:
        return BuddyColors.textSecondary;
    }
  }

  String _verificationLabel(Map<String, dynamic> verification) {
    switch (verification['status']) {
      case 'approved':
        return 'Guardianship verified';
      case 'pending':
        return 'Guardianship verification pending review';
      case 'rejected':
        final reason = verification['rejection_reason'];
        return 'Guardianship verification rejected'
            '${reason is String && reason.isNotEmpty ? ': $reason' : ''}';
      default:
        return 'Guardianship not verified yet';
    }
  }

  Future<void> _openVerificationSheet(GuardianLink link) async {
    final repo = ref.read(settingsGuardianRepoProvider);
    String relationship = 'parent';
    PlatformFile? idFile;
    PlatformFile? guardianshipFile;
    bool busy = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BuddyColors.surface,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          Future<void> pick({required bool isId}) async {
            final result = await FilePicker.pickFiles(
              type: FileType.custom,
              allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
            );
            if (result.isEmpty) return;
            setSheet(() {
              if (isId) {
                idFile = result.first;
              } else {
                guardianshipFile = result.first;
              }
            });
          }

          Future<void> submit() async {
            final id = idFile;
            final proof = guardianshipFile;
            if (id == null || proof == null) return;
            setSheet(() { busy = true; error = null; });
            try {
              final idUpload = await repo.uploadVerificationDocument(
                link.id,
                MultipartFile.fromBytes(await id.xFile.readAsBytes(), filename: id.name),
              );
              final proofUpload = await repo.uploadVerificationDocument(
                link.id,
                MultipartFile.fromBytes(await proof.xFile.readAsBytes(), filename: proof.name),
              );
              String urlOf(dynamic raw) {
                final data = raw is Map ? raw['data'] : null;
                return data is Map ? '${data['url'] ?? ''}' : '';
              }
              await repo.submitVerification(link.id, {
                'relationship': relationship,
                'id_document_url': urlOf(idUpload),
                'guardianship_document_url': urlOf(proofUpload),
              });
              if (sheetContext.mounted) Navigator.of(sheetContext).pop();
              await _load();
            } catch (_) {
              setSheet(() {
                error = 'Could not submit the documents.';
                busy = false;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Verify guardianship',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  'Upload a government ID and proof of guardianship. Only the review team sees them.',
                  style: TextStyle(fontSize: 12, color: BuddyColors.textSecondary),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: relationship,
                  decoration: const InputDecoration(labelText: 'Relationship'),
                  items: const [
                    DropdownMenuItem(value: 'parent', child: Text('Parent')),
                    DropdownMenuItem(value: 'legal_guardian', child: Text('Legal guardian')),
                    DropdownMenuItem(value: 'other', child: Text('Other legal caregiver')),
                  ],
                  onChanged: (value) => setSheet(() => relationship = value ?? 'parent'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => pick(isId: true),
                  icon: const Icon(Icons.badge_outlined, size: 16),
                  label: Text(idFile?.name ?? 'Choose ID document'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => pick(isId: false),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: Text(guardianshipFile?.name ?? 'Choose proof of guardianship'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: const TextStyle(fontSize: 12, color: BuddyColors.red)),
                ],
                const SizedBox(height: 14),
                BuddyButton(
                  label: busy ? 'Submitting…' : 'Submit for review',
                  onPressed: (busy || idFile == null || guardianshipFile == null) ? null : submit,
                  fullWidth: true,
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _guardianLinkCard(GuardianLink link) {
    final teen = link.teen;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  teen?.displayName ?? link.inviteEmail,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                // The API only ever emits pending/active/revoked; older code
                // checked for 'accepted', so a linked teen always rendered as
                // still-pending.
                link.status == 'active'
                    ? 'Linked'
                    : link.status == 'revoked'
                        ? 'Unlinked'
                        : 'Pending',
                style: TextStyle(
                  fontSize: 12,
                  color: link.status == 'active'
                      ? BuddyColors.green
                      : link.status == 'revoked'
                          ? BuddyColors.red
                          : BuddyColors.gold,
                ),
              ),
            ],
          ),
          if (link.status == 'active' && link.verification != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 13,
                    color: _verificationColor(link.verification!),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _verificationLabel(link.verification!),
                      style: TextStyle(
                        fontSize: 11,
                        color: _verificationColor(link.verification!),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (link.status == 'active' && link.verification?['status'] != 'approved') ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _openVerificationSheet(link),
                icon: const Icon(Icons.upload_file, size: 15),
                label: Text(link.verification?['status'] == 'rejected'
                    ? 'Re-submit documents'
                    : 'Verify guardianship'),
              ),
            ),
          ],
          if (link.status == 'active') ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Allow direct messages',
                style: TextStyle(fontSize: 13),
              ),
              value: link.permissions['allow_direct_messages'] == true,
              onChanged: (v) =>
                  _togglePermission(link, 'allow_direct_messages', v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Allow spends', style: TextStyle(fontSize: 13)),
              value: link.permissions['allow_spends'] == true,
              onChanged: (v) => _togglePermission(link, 'allow_spends', v),
            ),
          ],
          const SizedBox(height: 8),
          BuddyButton(
            label: 'Unlink',
            variant: BuddyButtonVariant.destructive,
            fullWidth: true,
            onPressed: () => _declineLink(link),
          ),
        ],
      ),
    );
  }

  Widget _teenLinkCard(GuardianLink link) {
    final guardian = link.guardian;
    // The API emits pending/active/revoked — 'accepted' never arrives, so
    // treating anything but 'accepted' as pending showed an Accept button on
    // links that were already active.
    final active = link.status == 'active';
    final pending = link.status == 'pending';
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            guardian?.displayName ?? link.inviteEmail,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            active
                ? 'Linked since ${link.acceptedAt ?? link.createdAt}'
                : pending
                    ? 'Pending invite'
                    : 'Link ended',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          if (pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: BuddyButton(
                    label: 'Accept',
                    fullWidth: true,
                    onPressed: () => _acceptLink(link),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: BuddyButton(
                    label: 'Decline',
                    variant: BuddyButtonVariant.destructive,
                    fullWidth: true,
                    onPressed: () => _declineLink(link),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}
