import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../shared/widgets/button.dart';
import '../../shared/widgets/input.dart';
import '../../shared/widgets/toast.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isLoading = false;
  bool _sent = false;

  late AuthRepository _authRepo;

  @override
  void initState() {
    super.initState();
    _authRepo = AuthRepository(ApiClient().dio);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleSendCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await _authRepo.forgotPassword(PasswordResetRequest(email: email));
      if (!mounted) return;
      setState(() => _sent = true);
      showToast(context, 'If that email is registered, a reset code was sent.', type: ToastType.success);
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          // The backend's own sentence (throttle, validation, outage) beats a
          // fixed string that would read as "your code was wrong".
          apiErrorMessage(e, fallback: 'Failed to send reset code.'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleReset() async {
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (email.isEmpty || code.isEmpty || password.isEmpty || confirm.isEmpty) {
      showToast(context, 'Please fill in all fields.', type: ToastType.error);
      return;
    }
    if (password != confirm) {
      showToast(context, 'Passwords do not match.', type: ToastType.error);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authRepo.resetPassword(
        PasswordResetConfirm(
          email: email,
          token: code,
          newPassword: password,
        ),
      );
      if (!mounted) return;
      showToast(context, 'Password reset. Please sign in.', type: ToastType.success);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        // Surface the server's real reason — a 429 throttle or a 422 must not
        // masquerade as "your code was wrong".
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Invalid or expired reset code.'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Icon(
                _sent ? Icons.mark_email_read_outlined : Icons.lock_reset,
                size: 64,
                color: _sent ? BuddyColors.green : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 24),
              Text(
                _sent
                    ? 'Enter the reset code sent to your email, then choose a new password.'
                    : 'Enter your email address and we\'ll send you a reset code.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
              ),
              const SizedBox(height: 24),
              BuddyInput(
                controller: _emailController,
                hint: 'Email address',
                keyboardType: TextInputType.emailAddress,
                prefixIcon: Icons.email_outlined,
                enabled: !_sent,
              ),
              if (!_sent) ...[
                const SizedBox(height: 24),
                BuddyButton(
                  label: 'Send Reset Code',
                  onPressed: _handleSendCode,
                  isLoading: _isLoading,
                  fullWidth: true,
                ),
              ] else ...[
                const SizedBox(height: 12),
                BuddyInput(
                  controller: _codeController,
                  hint: 'Reset code',
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.pin_outlined,
                ),
                const SizedBox(height: 12),
                BuddyInput(
                  controller: _passwordController,
                  hint: 'New password',
                  obscureText: true,
                  prefixIcon: Icons.lock_outline,
                ),
                const SizedBox(height: 12),
                BuddyInput(
                  controller: _confirmController,
                  hint: 'Confirm new password',
                  obscureText: true,
                  prefixIcon: Icons.lock_outline,
                ),
                const SizedBox(height: 24),
                BuddyButton(
                  label: 'Reset Password',
                  onPressed: _handleReset,
                  isLoading: _isLoading,
                  fullWidth: true,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isLoading ? null : _handleSendCode,
                  child: const Text('Resend code'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
