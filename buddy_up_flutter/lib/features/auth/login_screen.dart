import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../core/api/api_client.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/google_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../shared/widgets/button.dart';
import '../../shared/widgets/input.dart';
import '../../shared/widgets/otp_input.dart';
import '../../shared/widgets/toast.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import 'verify_registration_otp_screen.dart';
import 'totp_enrolment_state.dart';
import 'activation_prompt.dart';

enum LoginStep { credentials, otp, totp }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _rememberDevice = false;
  String _loginToken = '';
  String _maskedEmail = '';

  LoginStep _step = LoginStep.credentials;
  String _otpCode = '';
  late AuthRepository _authRepo;

  // Apple sign-in is an iOS-only option. Android builds (and web) must not
  // offer it: the Apple plugin flow fails on those platforms.
  bool get _showAppleSignIn =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _authRepo = AuthRepository(ApiClient().dio);
  }

  /// Web parity: a `next` query parameter returns the user to the flow they came
  /// from (e.g. the guardian invite acceptance page) after signing in.
  void _goNext() {
    final next = GoRouterState.of(context).uri.queryParameters['next'];
    if (next != null && next.startsWith('/') && !next.startsWith('//')) {
      context.go(next);
    } else {
      context.go('/feed');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin({bool reactivate = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final response = await _authRepo.login(
        LoginPayload(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          rememberMe: _rememberDevice,
          reactivate: reactivate,
        ),
      );
      if (response.requireOtp) {
        setState(() {
          _loginToken = response.loginToken;
          _maskedEmail = response.maskedEmail;
          _step = LoginStep.otp;
          _isLoading = false;
        });
      } else {
        await ref
            .read(authProvider.notifier)
            .setTokens(response.loginToken, '');
        if (mounted) {
          // GoRouter decides the landing spot: /onboarding for accounts that
          // have not completed the pipeline, /feed otherwise.
          _goNext();
        }
      }
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map<String, dynamic>;
        final message = data['message'] as String? ?? '';
        final inner = data['data'];
        if (inner is Map && inner['require_email_verification'] == true) {
          final token = inner['registration_token'] as String?;
          final email =
              inner['email'] as String? ?? _emailController.text.trim();
          if (token != null && mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => VerifyRegistrationOtpScreen(
                  registrationToken: token,
                  email: email,
                  unverifiedNotice: true,
                ),
              ),
            );
            return;
          }
        }
        // Deactivated accounts can reactivate by logging in again.
        if (inner is Map && inner['reactivatable'] == true && !reactivate) {
          await _showReactivateDialog(inner['hard_deletion_scheduled']);
          return;
        }
        if (mounted) {
          showToast(
            context,
            message.isNotEmpty ? message : 'Login failed.',
            type: ToastType.error,
          );
        }
      } else {
        if (mounted) {
          showToast(
            context,
            'Login failed. Please try again.',
            type: ToastType.error,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showReactivateDialog(dynamic hardDeletionScheduled) async {
    if (!mounted) return;
    final scheduledText =
        (hardDeletionScheduled == null ||
            hardDeletionScheduled == false ||
            (hardDeletionScheduled is String && hardDeletionScheduled.isEmpty))
        ? ''
        : ' Your account is scheduled for permanent deletion on $hardDeletionScheduled.';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BuddyColors.surface,
        title: const Text('Reactivate account?'),
        content: Text(
          'This account has been deactivated. Signing in again will reactivate it '
          'and restore your data.$scheduledText',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          BuddyButton(
            label: 'Reactivate',
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _handleLogin(reactivate: true);
    }
  }

  Future<void> _handleOtp(String otp) async {
    setState(() => _isLoading = true);
    try {
      final response = await _authRepo.verifyLoginOtp(
        LoginOTPSerializer(
          loginToken: _loginToken,
          otp: otp,
          rememberMe: _rememberDevice,
        ),
      );
      if (response.isComplete) {
        await ref
            .read(authProvider.notifier)
            .setTokens(response.access!, response.refresh!);
        await ref
            .read(authProvider.notifier)
            .setUserAndProfile(response.user!, response.profile!);
        if (response.user!.totpEnabled) {
          setState(() {
            _step = LoginStep.totp;
            _isLoading = false;
          });
        } else {
          if (mounted) _goNext();
        }
        return;
      }
      // Not complete and not the enrolment challenge: this screen has nothing
      // to continue with, so say so instead of storing null tokens.
      if (mounted) {
        showToast(context, 'Sign in again to continue.', type: ToastType.error);
      }
    } catch (e) {
      // Staff must have two-factor authentication. The email OTP was only just
      // verified -- that is the identity proof enrolment needs -- so the server
      // answers 403 `mfa_enrolment_required` with a short-lived enrolment
      // credential instead of tokens. Without this branch the operator sees a
      // generic failure and is stuck: the console 403s and /totp-setup would
      // 401 with no session to present.
      final enrolment = totpEnrolmentTokenFrom(e);
      if (enrolment != null) {
        ref.read(totpEnrolmentProvider.notifier).setToken(enrolment);
        if (mounted) context.go('/totp-setup');
        return;
      }
      if (mounted) {
        showToast(context, 'Invalid OTP. Try again.', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleTotp(String code) async {
    setState(() => _isLoading = true);
    try {
      final response = await _authRepo.totpChallenge({
        'temp_token': _loginToken,
        'code': code,
      });
      await ref
          .read(authProvider.notifier)
          .setTokens(response.access, response.refresh);
      await ref
          .read(authProvider.notifier)
          .setUserAndProfile(response.user, response.profile);
      if (mounted) _goNext();
    } catch (e) {
      if (mounted) {
        showToast(context, 'Invalid TOTP code.', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final String? credential = await GoogleAuth.getIdToken();
      if (credential == null) {
        return; // User cancelled the Google flow — no error UI.
      }

      final res = await _authRepo.googleLogin({'credential': credential});

      // A brand-new Google account is created but held for email activation.
      if (res.requireActivation) {
        if (mounted) await showActivationRequired(context, res.activationEmail);
        return;
      }

      // A challenge, not a session. Handle it before touching auth state --
      // handleLoginSuccess deliberately refuses these.
      if (res.requireTotp && res.tempToken != null) {
        setState(() {
          _loginToken = res.tempToken!;
          _step = LoginStep.totp;
          _isLoading = false;
        });
        return;
      }
      // Staff who have not enrolled 2FA yet get an email OTP even though they
      // just authenticated with Google: the IdP vouches for them to Google, not
      // to us. The OTP is the proof, and it is what unlocks the enrolment.
      if (res.requireOtp && res.loginToken != null) {
        setState(() {
          _loginToken = res.loginToken!;
          _step = LoginStep.otp;
          _isLoading = false;
        });
        return;
      }

      await ref.read(authProvider.notifier).handleLoginSuccess(res);
      // New Google emails are auto-registered by the backend; GoRouter sends
      // onboarding-incomplete accounts to /onboarding (consent first).
      if (mounted) _goNext();
    } catch (e) {
      if (GoogleAuth.isCancelled(e)) {
        return; // User cancelled mid-flow.
      }
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map<String, dynamic>;
        final message = data['message'] as String? ?? '';
        if (data['data']?['require_email_verification'] == true &&
            data['data'] is Map) {
          final inner = data['data'] as Map<String, dynamic>;
          final token = inner['registration_token'] as String?;
          final email = inner['email'] as String? ?? '';
          if (token != null && mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => VerifyRegistrationOtpScreen(
                  registrationToken: token,
                  email: email,
                  unverifiedNotice: true,
                ),
              ),
            );
            return;
          }
        }
        if (mounted) {
          showToast(
            context,
            message.isNotEmpty ? message : 'Google Sign-In failed.',
            type: ToastType.error,
          );
        }
      } else {
        final hint = GoogleAuth.configurationHint(e);
        if (mounted) {
          showToast(
            context,
            hint ?? 'Google Sign-In failed: $e',
            type: ToastType.error,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (!_showAppleSignIn) return;
    setState(() => _isLoading = true);
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final res = await _authRepo.appleLogin({
        'identity_token': credential.identityToken,
        'authorization_code': credential.authorizationCode,
        'first_name': credential.givenName,
        'last_name': credential.familyName,
      });
      if (res.requireActivation) {
        if (mounted) await showActivationRequired(context, res.activationEmail);
        return;
      }
      await ref.read(authProvider.notifier).handleLoginSuccess(res);
      // GoRouter sends onboarding-incomplete accounts to /onboarding.
      if (mounted) _goNext();
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map<String, dynamic>;
        final message = data['message'] as String? ?? '';
        if (data['data']?['require_email_verification'] == true &&
            data['data'] is Map) {
          final inner = data['data'] as Map<String, dynamic>;
          final token = inner['registration_token'] as String?;
          final email = inner['email'] as String? ?? '';
          if (token != null && mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => VerifyRegistrationOtpScreen(
                  registrationToken: token,
                  email: email,
                  unverifiedNotice: true,
                ),
              ),
            );
            return;
          }
        }
        if (mounted) {
          showToast(
            context,
            message.isNotEmpty ? message : 'Apple Sign-In failed.',
            type: ToastType.error,
          );
        }
      } else {
        if (mounted) {
          showToast(context, 'Apple Sign-In failed: $e', type: ToastType.error);
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/logo-dark.png',
                  height: 44,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 8),
                Text(
                  _step == LoginStep.credentials
                      ? 'Sign in to your account'
                      : _step == LoginStep.otp
                      ? 'Enter the code sent to $_maskedEmail'
                      : 'Enter your authenticator code',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 32),
                if (_step == LoginStep.credentials) _buildCredentialsForm(),
                if (_step == LoginStep.otp) _buildOtpForm(),
                if (_step == LoginStep.totp) _buildTotpForm(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCredentialsForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          BuddyInput(
            controller: _emailController,
            hint: 'Email address',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (v) =>
                v == null || v.isEmpty ? 'Enter your email' : null,
          ),
          const SizedBox(height: 16),
          BuddyInput(
            controller: _passwordController,
            hint: 'Password',
            obscureText: true,
            prefixIcon: Icons.lock_outlined,
            validator: (v) =>
                v == null || v.isEmpty ? 'Enter your password' : null,
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _rememberDevice,
            activeColor: BuddyColors.green,
            title: const Text('Remember this device'),
            subtitle: Text(
              _rememberDevice
                  ? 'Keeps this device signed in until you sign out or revoke it.'
                  : 'If not selected, this authenticated session lasts 7 days.',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _rememberDevice = value ?? false),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
              ),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: 24),
          BuddyButton(
            label: 'Sign In',
            onPressed: _handleLogin,
            isLoading: _isLoading,
            fullWidth: true,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(child: Divider(color: BuddyColors.surfaceRaised)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'OR',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
              const Expanded(child: Divider(color: BuddyColors.surfaceRaised)),
            ],
          ),
          const SizedBox(height: 16),
          BuddyButton(
            label: 'Continue with Google',
            onPressed: _handleGoogleSignIn,
            isLoading: _isLoading,
            fullWidth: true,
            icon: Icons.g_mobiledata,
          ),
          if (_showAppleSignIn) ...[
            const SizedBox(height: 8),
            BuddyButton(
              label: 'Continue with Apple',
              onPressed: _handleAppleSignIn,
              isLoading: _isLoading,
              fullWidth: true,
              icon: Icons.apple,
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Don't have an account? ",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
                child: const Text('Sign Up'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOtpForm() {
    return Column(
      children: [
        OtpInput(
          length: 6,
          enabled: !_isLoading,
          onCompleted: _handleOtp,
          onChanged: (code) => setState(() => _otpCode = code),
        ),
        const SizedBox(height: 24),
        BuddyButton(
          label: 'Verify Code',
          // The button used to be a no-op, so a code that did not auto-submit
          // left the screen stuck. It now submits exactly what is on screen.
          onPressed: _isLoading || _otpCode.length != 6
              ? null
              : () => _handleOtp(_otpCode),
          isLoading: _isLoading,
          fullWidth: true,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            _handleLogin();
          },
          child: const Text('Resend code'),
        ),
        TextButton(
          onPressed: () => setState(() => _step = LoginStep.credentials),
          child: const Text('Back to login'),
        ),
      ],
    );
  }

  Widget _buildTotpForm() {
    return Column(
      children: [
        OtpInput(length: 6, enabled: !_isLoading, onCompleted: _handleTotp),
        const SizedBox(height: 24),
        BuddyButton(
          label: 'Verify',
          onPressed: _isLoading ? null : () {},
          isLoading: _isLoading,
          fullWidth: true,
        ),
      ],
    );
  }
}
