import 'dart:io';

import '../../../data/models/routine.dart';
import '../../../shared/widgets/post_share_card.dart';

/// Routine share card: delegates to the single web-parity renderer
/// ([PostShareCardRenderer]) with a routine-shaped metrics payload, so a
/// downloaded routine card is the same card as a downloaded post card.
class RoutineShareCardRenderer {
  static const double width = PostShareCardRenderer.width;
  static const double height = PostShareCardRenderer.height;

  Future<File> render(
    Routine routine, {
    ShareCardOptions options = const ShareCardOptions(),
  }) async {
    final title = routine.displayName.isNotEmpty
        ? routine.displayName
        : routine.name;
    return PostShareCardRenderer().renderShareCard(
      authorName: '',
      username: '',
      body: routine.completedToday ? 'Complete today' : '',
      workout: {
        'routine_name': title,
        'streak': routine.streak,
        'target': routine.target,
        'unit': routine.unit,
        'checkin_count': routine.checkinCount,
        'type': routine.type,
      },
      postType: 'workout_log',
      fileName: 'buddyup_routine_${routine.id}.png',
      options: options,
    );
  }
}
