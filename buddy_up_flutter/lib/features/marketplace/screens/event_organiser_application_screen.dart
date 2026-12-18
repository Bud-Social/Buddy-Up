import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/input.dart';
import '../providers/applications_provider.dart';
import '../providers/marketplace_provider.dart';

/// Apply to become an event organiser.
///
/// One live application at a time: the backend reuses a draft or a
/// `more_info_needed` row, so pressing submit twice updates rather than
/// duplicates. A rejected application stays in history and this form starts a
/// fresh draft the next time.
class EventOrganiserApplicationScreen extends ConsumerStatefulWidget {
  const EventOrganiserApplicationScreen({super.key});

  @override
  ConsumerState<EventOrganiserApplicationScreen> createState() =>
      _EventOrganiserApplicationScreenState();
}

class _EventOrganiserApplicationScreenState
    extends ConsumerState<EventOrganiserApplicationScreen> {
  String _orgType = 'individual';
  final _businessName = TextEditingController();
  final _registration = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();
  final _website = TextEditingController();
  final _bio = TextEditingController();

  bool _agreed = false;
  bool _submitting = false;
  String? _serverError;

  @override
  void dispose() {
    _businessName.dispose();
    _registration.dispose();
    _phone.dispose();
    _city.dispose();
    _country.dispose();
    _website.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_agreed) {
      setState(() => _serverError = 'Accept the organiser policy before submitting.');
      return;
    }
    setState(() {
      _submitting = true;
      _serverError = null;
    });
    try {
      await ref.read(marketplaceRepositoryProvider).applyAsEventOrganiser({
        'org_type': _orgType,
        'business_name': _businessName.text.trim(),
        'business_registration_number': _registration.text.trim(),
        'contact_phone': _phone.text.trim(),
        'city': _city.text.trim(),
        'country': _country.text.trim(),
        'website_url': _website.text.trim(),
        'bio': _bio.text.trim(),
        'agreed_to_policy': true,
        'submit': true,
      });
      ref.invalidate(myApplicationsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Organiser application submitted.')),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _serverError = apiErrorMessage(
              e,
              fallback: 'Could not submit your application.',
            ));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Event organiser application')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Run events on BuddyUp',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Approval is reviewed by the team. Once approved, the Events '
            'portal appears in your sidebar.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: _orgType,
            decoration: const InputDecoration(labelText: 'Organising as'),
            items: const [
              DropdownMenuItem(value: 'individual', child: Text('Individual')),
              DropdownMenuItem(value: 'company', child: Text('Company / Organisation')),
              DropdownMenuItem(value: 'shop', child: Text('Shop / Business')),
              DropdownMenuItem(value: 'gym', child: Text('Gym')),
            ],
            onChanged: (value) => setState(() => _orgType = value ?? 'individual'),
          ),
          const SizedBox(height: 14),
          BuddyInput(
            label: 'Business / organiser name',
            hint: 'Optional for individuals',
            controller: _businessName,
          ),
          const SizedBox(height: 14),
          BuddyInput(
            label: 'Registration number',
            hint: 'Optional',
            controller: _registration,
          ),
          const SizedBox(height: 14),
          BuddyInput(
            label: 'Contact phone',
            hint: '+254 712 345 678',
            controller: _phone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 14),
          BuddyInput(label: 'City', hint: 'Nairobi', controller: _city),
          const SizedBox(height: 14),
          BuddyInput(label: 'Country', hint: 'Kenya', controller: _country),
          const SizedBox(height: 14),
          BuddyInput(
            label: 'Website',
            hint: 'https://…',
            controller: _website,
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 14),
          BuddyInput(
            label: 'Tell us about the events you run',
            hint: 'What kind of events, how often, for whom',
            controller: _bio,
            maxLines: 4,
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: _agreed,
            onChanged: (value) => setState(() {
              _agreed = value ?? false;
              _serverError = null;
            }),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'I agree to the event organiser policy and confirm the '
              'information above is accurate.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
            ),
          ),
          if (_serverError != null) ...[
            const SizedBox(height: 8),
            Text(
              _serverError!,
              style: TextStyle(fontSize: 12, color: cs.error, height: 1.4),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: BuddyColors.green),
            child: _submitting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Submit application'),
          ),
        ],
      ),
    );
  }
}
