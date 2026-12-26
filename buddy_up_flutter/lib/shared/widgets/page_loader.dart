import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class PageLoader extends StatelessWidget {
  final bool fullScreen;
  final String? message;

  const PageLoader({
    super.key,
    this.fullScreen = true,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 32,
          height: 32,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: buddyGreenText(context),
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: 16),
          Text(
            message!,
            style: const TextStyle(
              color: BuddyColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ],
    );

    if (fullScreen) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator(color: buddyGreenText(context))),
      );
    }
    return Center(child: content);
  }
}
