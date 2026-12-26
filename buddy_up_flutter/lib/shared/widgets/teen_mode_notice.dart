import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';

/// A quiet, informational notice for 16-17 accounts.
///
/// The restrictions are enforced by the API; this only explains them. It is
/// driven by the server's persisted `User.isAdult`, never a local guess.
class TeenModeNotice extends ConsumerWidget {
  const TeenModeNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null || user.isAdult) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: buddyGreenText(context).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, size: 15, color: buddyGreenText(context)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Teen account: content is limited to what is safe for 16-17, and some '
              'features may be limited by your guardian.',
              style: TextStyle(
                fontSize: 11, color: BuddyColors.textSecondary, height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
