import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/data/models/post.dart';

/// Regression: the feed comment serializer emits `id` as an int (auto pk)
/// and `parent_id` as the int self-FK id, while the Dart model types both as
/// String. The generated parser used to throw `type 'int' is not a
/// subtype of type 'String'`, which took the whole comments list down
/// ("Could not load comments.") even though the create call succeeded.
void main() {
  test('parses comment rows with int ids and parent_id', () {
    final comment = Comment.fromJson({
      'id': 1,
      'post_id': 'b90d2673-53cb-47cd-8f9d-80dd600b34cc',
      'author_data': {
        'user_id': 'u1',
        'username': 'alice',
        'display_name': 'Alice',
        'avatar_url': '',
      },
      'body': 'nice post',
      'media_type': 'text',
      'media_url': null,
      'sticker_pack': null,
      'parent_id': null,
      'is_anonymous': false,
      'reply_count': 0,
      'reaction_counts': <String, int>{},
      'user_reaction': null,
      'created_at': '2026-01-01T00:00:00Z',
    });
    expect(comment.id, '1');
    expect(comment.postId, 'b90d2673-53cb-47cd-8f9d-80dd600b34cc');
    expect(comment.parentId, isNull);
    expect(comment.body, 'nice post');
  });

  test('parses a reply whose parent_id is the int id of the root', () {
    final comment = Comment.fromJson({
      'id': 2,
      'post_id': 'b90d2673-53cb-47cd-8f9d-80dd600b34cc',
      'author_data': {
        'user_id': 'u1',
        'username': 'alice',
        'display_name': 'Alice',
        'avatar_url': '',
      },
      'body': 'a reply',
      'media_type': 'text',
      'media_url': null,
      'sticker_pack': null,
      'parent_id': 1,
      'is_anonymous': false,
      'reply_count': 0,
      'reaction_counts': <String, int>{},
      'user_reaction': null,
      'created_at': '2026-01-01T00:01:00Z',
    });
    expect(comment.id, '2');
    expect(comment.parentId, '1');
  });
}
