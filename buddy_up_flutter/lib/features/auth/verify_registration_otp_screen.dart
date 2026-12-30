import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api/api_client.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../shared/widgets/otp_input.dart';
import '../../shared/widgets/toast.dart';
import 'totp_enrolment_state.dart';

class VerifyRegistrationOtpScreen extends ConsumerStatefulWidget {
  final String registrationToken;
  final String email;

  /// Set when the user was redirected here from a login attempt — the screen
  /// then explains that the account was never verified.
  final bool unverifiedNotice;

  /// Set for a 16–17 sign-up: once the address is proven, setup ends on the
  /// guardian-linking screen instead of the feed (a minor account is co-owned
  /// and cannot be used until a guardian confirms it).
  final bool requiresGuardian;

  const VerifyRegistrationOtpScreen({
    super.key,
    required this.registrationToken,
    required this.email,
    this.unverifiedNotice = false,
    this.requiresGuardian = false,
  });

  @override
  ConsumerState<VerifyRegistrationOtpScreen> createState() =>
      _VerifyRegistrationOtpScreenState();
}

class _VerifyRegistrationOtpScreenState
    extends ConsumerState<VerifyRegistrationOtpScreen> {
  bool _isLoading = false;
  bool _resending = false;
  late AuthRepository _authRepo;

  @override
  void initState() {
    super.initState();
    _authRepo = AuthRepository(ApiClient().dio);
  }

  Future<void> _handleOtp(String otp) async {
    setState(() => _isLoading = true);
    try {
      final response = await _authRepo.verifyRegistrationOtp(
        RegistrationOTPSerializer(
          registrationToken: widget.registrationToken,
          otp: otp,
        ),
      );
      if (response.isComplete) {
        await ref.read(authProvider.notifier).setTokens(response.access!, response.refresh!);
        await ref.read(authProvider.notifier).setUserAndProfile(response.user!, response.profile!);
        if (mounted) {
          // go_router owns this Navigator as a page list with no
          // `onGenerateRoute`, so `pushNamedAndRemoveUntil('/onboarding')` could
          // never resolve a route name here — it threw into the catch below and
          // a correct code was reported as "Invalid code". `context.go` is the
          // router's own API, and it also drops this pushed screen so back
          // cannot return to a consumed code.
          //
          // A minor hands onboarding the guardian-linking destination, because
          // the router forces onboarding first and would otherwise dump them on
          // the feed.
          context.go(
            widget.requiresGuardian
                ? '/onboarding?next=${Uri.encodeComponent('/settings/family')}'
                : '/onboarding',
          );
        }
        return;
      }
      // A challenge rather than a session, and not the enrolment one. The
      // staff-enrolment gate answers 403 and is handled in the catch below, so
      // landing here means something else -- a challenge this screen does not
      // know how to continue. Say so rather than pretending the code was wrong.
      if (mounted) {
        showToast(context, 'Sign in again to continue.', type: ToastType.error);
      }
    } catch (e) {
      // `mfa_enrolment_required` arrives here rather than as a 200: the gate
      // refuses before any token is minted, and it carries the credential that
      // opens the enrolment screen.
      final enrolment = totpEnrolmentTokenFrom(e);
      if (enrolment != null && mounted) {
        ref.read(totpEnrolmentProvider.notifier).setToken(enrolment);
        context.go('/totp-setup');
        return;
      }
      if (mounted) showToast(context, 'Invalid code. Try again.', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleResend() async {
    setState(() => _resending = true);
    try {
      await _authRepo.resendRegistrationOtp({
        'registration_token': widget.registrationToken,
        'channel': 'email',
      });
      if (mounted) showToast(context, 'New OTP sent to your email.', type: ToastType.success);
    } catch (e) {
      if (mounted) showToast(context, 'Failed to resend OTP. Please try again.', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Email')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
          children: [
            const SizedBox(height: 32),
            const Icon(Icons.mark_email_unread, size: 64, color: BuddyColors.green),
            const SizedBox(height: 24),
            if (widget.unverifiedNotice) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BuddyColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BuddyColors.green.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'Your account isn\'t verified yet — enter the OTP we emailed you, or tap Resend for a new one.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Enter the verification code',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
            ),
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit code to ${widget.email}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
              ),
              const SizedBox(height: 32),
              OtpInput(length: 6, enabled: !_isLoading, onCompleted: _handleOtp),
              const SizedBox(height: 24),
              TextButton(
                onPressed: _resending ? null : _handleResend,
                child: Text(_resending ? 'Sending...' : 'Resend code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
