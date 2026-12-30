import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../core/api/api_client.dart';
import '../../core/env/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/age_gating.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../shared/widgets/button.dart';
import '../../shared/widgets/input.dart';
import '../../shared/widgets/toast.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/google_auth.dart';
import 'verify_registration_otp_screen.dart';
import 'activation_prompt.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _guardianNameController = TextEditingController();
  final _guardianEmailController = TextEditingController();
  final _guardianPhoneController = TextEditingController();
  bool _isLoading = false;
  bool _acceptedTerms = false;
  bool _acceptedPrivacy = false;
  bool _acceptedGuidelines = false;
  DateTime? _dob;
  late AuthRepository _authRepo;

  // Apple sign-in is an iOS-only option; hide it on Android and web.
  bool get _showAppleSignIn =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static final RegExp _usernamePattern = RegExp(r'^[A-Za-z0-9_]{3,30}$');
  Timer? _usernameTimer;
  int _usernameCheckId = 0;
  // checking | available | taken | invalid | unknown (endpoint unreachable)
  String? _usernameStatus;

  String? get _usernameHint {
    switch (_usernameStatus) {
      case 'checking':
        return 'Checking availability…';
      case 'available':
        return '✓ Username available';
      case 'taken':
        return 'This username is already taken';
      case 'invalid':
        return '3-30 letters, numbers and underscores only';
      case 'unknown':
        return 'Availability will be checked when you sign up';
      default:
        return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _authRepo = AuthRepository(ApiClient().dio);
  }

  @override
  void dispose() {
    _usernameTimer?.cancel();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    _guardianNameController.dispose();
    _guardianEmailController.dispose();
    _guardianPhoneController.dispose();
    super.dispose();
  }

  int? get _age => _dob == null ? null : AgeGating.calculateAge(_dob!);
  bool get _isMinor => _age != null && _age! >= 16 && _age! < 18;

  String _formatDob(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
    );
    if (picked != null) setState(() => _dob = picked);
  }

  void _onUsernameChanged(String value) {
    _usernameTimer?.cancel();
    final candidate = value.trim();
    final id = ++_usernameCheckId;
    if (candidate.isEmpty) {
      if (mounted) setState(() => _usernameStatus = null);
      return;
    }
    if (!_usernamePattern.hasMatch(candidate)) {
      if (mounted) setState(() => _usernameStatus = 'invalid');
      return;
    }
    if (mounted) setState(() => _usernameStatus = 'checking');
    _usernameTimer = Timer(const Duration(milliseconds: 500), () {
      _checkUsername(candidate, id);
    });
  }

  Future<void> _checkUsername(String username, int id) async {
    try {
      final response = await Dio().get<Map<String, dynamic>>(
        '${Env.apiBaseUrl}/auth/check-username/',
        queryParameters: {'username': username},
        options: Options(headers: const {'User-Agent': 'BuddyUp-Fit-App'}),
      );
      final data = response.data;
      if (!mounted || id != _usernameCheckId || data == null) return;
      final payload = data['data'] is Map ? data['data'] as Map : data;
      final available = payload['available'] == true;
      setState(
        () => _usernameStatus = available
            ? 'available'
            : (payload['reason'] == 'invalid' ? 'invalid' : 'taken'),
      );
    } catch (_) {
      if (!mounted || id != _usernameCheckId) return;
      // The check endpoint may not be deployed yet; the register serializer
      // still validates the username, so do not block sign-up on this.
      setState(() => _usernameStatus = 'unknown');
    }
  }

  String _registrationError(Object e) {
    if (e is DioException && e.response?.data is Map) {
      final data = e.response!.data as Map;
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final firstKey = errors.keys.first;
        final messages = errors[firstKey];
        if (messages is List && messages.isNotEmpty) {
          return '$firstKey: ${messages.first}';
        }
      }
      final message = data['message'] as String?;
      if (message != null && message.isNotEmpty) return message;
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_usernameStatus == 'checking') {
      showToast(
        context,
        'Still checking username availability.',
        type: ToastType.error,
      );
      return;
    }
    if (_usernameStatus == 'taken' || _usernameStatus == 'invalid') {
      showToast(
        context,
        'Please choose an available username.',
        type: ToastType.error,
      );
      return;
    }
    if (!_acceptedTerms || !_acceptedPrivacy) {
      showToast(
        context,
        'You must accept the terms and privacy policy.',
        type: ToastType.error,
      );
      return;
    }
    final dob = _dob;
    if (dob == null) {
      showToast(
        context,
        'Please enter your date of birth.',
        type: ToastType.error,
      );
      return;
    }
    final age = AgeGating.calculateAge(dob);
    if (age < 16) {
      showToast(
        context,
        'You must be at least 16 years old to join BuddyUp Fit.',
        type: ToastType.error,
      );
      return;
    }
    // 16-17 year olds need guardian details (at least one field), mirroring web.
    if (age < 18) {
      final hasGuardian =
          _guardianNameController.text.trim().isNotEmpty ||
          _guardianEmailController.text.trim().isNotEmpty ||
          _guardianPhoneController.text.trim().isNotEmpty;
      if (!hasGuardian) {
        showToast(
          context,
          'Guardian name, email or phone is required for members under 18.',
          type: ToastType.error,
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      final response = await _authRepo.register(
        RegisterPayload(
          email: _emailController.text.trim(),
          phone: _phoneController.text.isNotEmpty
              ? _phoneController.text.trim()
              : null,
          password: _passwordController.text,
          dob: _formatDob(dob),
          username: _usernameController.text.trim(),
          displayName: _displayNameController.text.trim(),
          acceptedTerms: _acceptedTerms,
          acceptedPrivacy: _acceptedPrivacy,
          acceptedGuidelines: _acceptedGuidelines,
          is16Plus: age >= 16,
          guardianName:
              age < 18 && _guardianNameController.text.trim().isNotEmpty
              ? _guardianNameController.text.trim()
              : null,
          guardianEmail:
              age < 18 && _guardianEmailController.text.trim().isNotEmpty
              ? _guardianEmailController.text.trim()
              : null,
          guardianPhone:
              age < 18 && _guardianPhoneController.text.trim().isNotEmpty
              ? _guardianPhoneController.text.trim()
              : null,
        ),
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => VerifyRegistrationOtpScreen(
              registrationToken: response.registrationToken,
              email: response.email,
              // 16–17 sign-ups are co-owned: after verification they must
              // land on guardian linking, not the feed.
              requiresGuardian: age < 18,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          'Registration failed: ${_registrationError(e)}',
          type: ToastType.error,
        );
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
      if (res.requireActivation) {
        if (mounted) await showActivationRequired(context, res.activationEmail);
        return;
      }
      await ref.read(authProvider.notifier).handleLoginSuccess(res);
      // New Google emails are auto-registered by the backend; GoRouter sends
      // onboarding-incomplete accounts to /onboarding (consent first).
      if (mounted) context.go('/feed');
    } catch (e) {
      if (GoogleAuth.isCancelled(e)) {
        return; // User cancelled mid-flow.
      }
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map<String, dynamic>;
        final message = data['message'] as String? ?? '';
        if (message.toLowerCase().contains('verify your email') &&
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
      if (mounted) context.go('/feed');
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map<String, dynamic>;
        final message = data['message'] as String? ?? '';
        if (message.toLowerCase().contains('verify your email') &&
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
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BuddyInput(
                  controller: _displayNameController,
                  label: 'Display Name',
                  hint: 'Your public name',
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                BuddyInput(
                  controller: _usernameController,
                  label: 'Username',
                  hint: 'Choose a username',
                  prefixIcon: Icons.alternate_email,
                  onChanged: _onUsernameChanged,
                  suffixIcon: _usernameStatus == 'checking'
                      ? Icons.hourglass_top
                      : _usernameStatus == 'available'
                      ? Icons.check_circle
                      : _usernameStatus == 'taken' ||
                            _usernameStatus == 'invalid'
                      ? Icons.error_outline
                      : null,
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return 'Required';
                    if (!_usernamePattern.hasMatch(value)) {
                      return '3-30 letters, numbers and underscores';
                    }
                    if (_usernameStatus == 'taken') {
                      return 'This username is already taken';
                    }
                    return null;
                  },
                ),
                if (_usernameHint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _usernameHint!,
                      style: TextStyle(
                        fontSize: 12,
                        color: _usernameStatus == 'available'
                            ? BuddyColors.green
                            : _usernameStatus == 'taken' ||
                                  _usernameStatus == 'invalid'
                            ? Colors.red
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                BuddyInput(
                  controller: _emailController,
                  label: 'Email',
                  hint: 'your@email.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (!v.contains('@')) return 'Invalid email';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                BuddyInput(
                  controller: _phoneController,
                  label: 'Phone (optional)',
                  hint: '+1234567890',
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    'Optional. Leave it blank if you prefer.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                BuddyInput(
                  controller: _passwordController,
                  label: 'Password',
                  obscureText: true,
                  prefixIcon: Icons.lock_outlined,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v.length < 8) return 'At least 8 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                BuddyInput(
                  controller: _confirmPasswordController,
                  label: 'Confirm Password',
                  obscureText: true,
                  prefixIcon: Icons.lock_outlined,
                  validator: (v) {
                    if (v != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Real DOB input — the backend age-gates registrations.
                InkWell(
                  onTap: _pickDob,
                  borderRadius: BorderRadius.circular(16),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date of Birth',
                      labelStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      prefixIcon: Icon(
                        Icons.cake_outlined,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      filled: true,
                      fillColor: BuddyColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    child: Text(
                      _dob == null
                          ? 'Select your date of birth'
                          : _formatDob(_dob!),
                      style: TextStyle(
                        fontSize: 15,
                        color: _dob == null
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (_age != null && _age! < 16)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'You must be at least 16 years old to join BuddyUp Fit.',
                      style: TextStyle(color: BuddyColors.red, fontSize: 12),
                    ),
                  ),
                if (_isMinor) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BuddyColors.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Guardian Details',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Because you are 16 or 17, we need a parent or guardian. '
                          'Provide at least one contact (name, email or phone).',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        BuddyInput(
                          controller: _guardianNameController,
                          label: 'Guardian Name',
                          hint: 'Parent or guardian name',
                        ),
                        const SizedBox(height: 8),
                        BuddyInput(
                          controller: _guardianEmailController,
                          label: 'Guardian Email',
                          hint: 'guardian@email.com',
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 8),
                        BuddyInput(
                          controller: _guardianPhoneController,
                          label: 'Guardian Phone',
                          hint: '+1234567890',
                          keyboardType: TextInputType.phone,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _RoleApplyNotice(),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _acceptedTerms,
                  onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                  title: GestureDetector(
                    onTap: () => context.push('/terms'),
                    child: const Text(
                      'I accept the Terms of Service',
                      style: TextStyle(
                        fontSize: 14,
                        decoration: TextDecoration.underline,
                        color: BuddyColors.green,
                      ),
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                CheckboxListTile(
                  value: _acceptedPrivacy,
                  onChanged: (v) =>
                      setState(() => _acceptedPrivacy = v ?? false),
                  title: GestureDetector(
                    onTap: () => context.push('/privacy'),
                    child: const Text(
                      'I accept the Privacy Policy',
                      style: TextStyle(
                        fontSize: 14,
                        decoration: TextDecoration.underline,
                        color: BuddyColors.green,
                      ),
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                CheckboxListTile(
                  value: _acceptedGuidelines,
                  onChanged: (v) =>
                      setState(() => _acceptedGuidelines = v ?? false),
                  title: GestureDetector(
                    onTap: () => context.push('/community-guidelines'),
                    child: const Text(
                      'I accept the Community Guidelines',
                      style: TextStyle(
                        fontSize: 14,
                        decoration: TextDecoration.underline,
                        color: BuddyColors.green,
                      ),
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 24),
                BuddyButton(
                  label: 'Create Account',
                  onPressed: _handleRegister,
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
                      'Already have an account? ',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Sign In'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Replaces the "I am a… Trainer / Practitioner" chips that used to sit here.
///
/// **Why the chips are gone.** `Profile.role` used to be self-declared: the
/// register form set it and the server wrote it straight onto the profile, so a
/// `{"role": "trainer"}` POST produced a trainer and every permission class
/// gated on `role` alone then treated them as one. `RegisterSerializer` now
/// refuses anything but `"user"` and names the route that actually grants a
/// role.
///
/// Leaving the chips would have been worse than either option: the form would
/// show a control the server rejects, and the 400 would arrive as a raw
/// validation error at the bottom of a long sign-up form. So the choice is
/// replaced by a pointer to the application flow — which is the only thing a
/// person who wants to be a trainer can actually do, and which still takes two
/// members of staff to settle.
class _RoleApplyNotice extends StatelessWidget {
  const _RoleApplyNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: BuddyColors.surface,
        borderRadius: BorderRadius.all(Radius.circular(12)),
        border: Border.fromBorderSide(
          BorderSide(color: BuddyColors.surfaceRaised),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.how_to_reg_outlined,
                size: 15,
                color: BuddyColors.green,
              ),
              const SizedBox(width: 8),
              Text(
                'Trainer, practitioner or business owner?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Those are applied for and reviewed — they cannot be chosen at '
            'sign-up. Create your account as a member, then submit an '
            'application from Settings → Verification. It still needs two '
            'members of staff to approve before it takes effect.',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
