import 'dart:io';

import '../../../data/models/analytics.dart';
import '../../../shared/widgets/post_share_card.dart';

/// Activity share card: delegates to the single web-parity renderer
/// ([PostShareCardRenderer]) with an activity-shaped metrics payload, so a
/// downloaded activity card is the same card as a downloaded post card.
class ActivityShareCardRenderer {
  static const double width = PostShareCardRenderer.width;
  static const double height = PostShareCardRenderer.height;

  Future<File> render(
    ActivityRecent activity,
    String label, {
    ShareCardOptions options = const ShareCardOptions(),
    String authorName = '',
    String username = '',
    String? avatarUrl,
  }) async {
    final type = activity.activityType.isNotEmpty
        ? activity.activityType
        : label.toLowerCase();
    final id = activity.id.isEmpty
        ? '${DateTime.now().millisecondsSinceEpoch}'
        : activity.id;
    return PostShareCardRenderer().renderShareCard(
      authorName: authorName,
      username: username,
      avatarUrl: avatarUrl,
      workout: {
        'activity_type': type,
        'distance_km': activity.distanceKm,
        'duration_seconds': activity.durationSeconds,
        'avg_pace': activity.avgPace,
        'steps': activity.steps,
        'calories_burned': activity.caloriesBurned,
        'route': activity.route,
      },
      postType: 'workout_log',
      fileName: 'buddyup_activity_$id.png',
      options: options,
    );
  }
}
