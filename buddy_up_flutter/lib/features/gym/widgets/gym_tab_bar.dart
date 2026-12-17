import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class GymTabBar extends StatelessWidget {
  final int activeIndex;
  final bool showReviews;
  final void Function(int index)? onTabChanged;

  const GymTabBar({
    super.key,
    required this.activeIndex,
    this.showReviews = true,
    this.onTabChanged,
  });

  static const feedTab = 'Feed';
  static const scheduleTab = 'Schedule';
  static const eventsTab = 'Events';
  static const livesTab = 'Lives';
  static const sessionsTab = 'Sessions';
  static const coachesTab = 'Coaches';
  static const offeringsTab = 'Programmes';
  static const shopTab = 'Shop';
  static const membersTab = 'Members';
  static const reviewsTab = 'Reviews';
  static const aboutTab = 'About';

  static List<String> tabsFor(bool showReviews) => [
        feedTab,
        scheduleTab,
        eventsTab,
        livesTab,
        sessionsTab,
        coachesTab,
        offeringsTab,
        shopTab,
        membersTab,
        if (showReviews) reviewsTab,
        aboutTab,
      ];

  @override
  Widget build(BuildContext context) {
    final tabs = tabsFor(showReviews);
    return SizedBox(
      height: 44,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              GestureDetector(
                onTap: () => onTabChanged?.call(i),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == activeIndex
                            ? BuddyColors.green
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    tabs[i],
                    style: TextStyle(
                      color: i == activeIndex
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight:
                          i == activeIndex ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
