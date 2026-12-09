import 'package:buddy_up_flutter/core/api/envelope.dart';
import 'package:buddy_up_flutter/data/repositories/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// A post row shaped like the backend PostSerializer output.
Map<String, dynamic> postRow(Map<String, dynamic> overrides) => {
  'id': 'p1',
  'author_data': {
    'user_id': 'u1',
    'username': 'alex',
    'display_name': 'Alex',
    'avatar_url': '',
  },
  'post_type': 'text',
  'body': 'Morning session done',
  'is_anonymous': false,
  'media_urls': <String>[],
  'media': <dynamic>[],
  'is_repost': false,
  'created_at': '2026-01-05T08:00:00Z',
  'updated_at': '2026-01-05T08:00:00Z',
  ...overrides,
};

void main() {
  group('parseProfilePosts', () {
    test('envelope {data:[...]} with pagination parses', () {
      final raw = {
        'success': true,
        'data': [postRow(const {})],
        'message': 'OK',
        'pagination': {
          'count': 21,
          'page': 1,
          'page_size': 20,
          'has_next': true,
          'has_previous': false,
        },
      };

      final posts = parseProfilePosts(raw);

      expect(posts, hasLength(1));
      expect(posts.single.id, 'p1');
      expect(posts.single.body, 'Morning session done');
      expect(posts.single.authorData.username, 'alex');
      expect(hasNextPage(raw), isTrue);
    });

    test('legacy {results} and bare list shapes still parse', () {
      expect(
        parseProfilePosts({
          'results': [postRow(const {})],
        }),
        hasLength(1),
      );
      expect(parseProfilePosts([postRow(const {})]), hasLength(1));
    });

    test('reposts rows keep reposted_by / reposted_at / gym extras', () {
      final raw = {
        'success': true,
        'data': [
          postRow({
            'reposted_by': {
              'username': 'sam',
              'display_name': 'Sam',
              'avatar_url': '',
              'user_id': 'u2',
            },
            'reposted_at': '2026-01-06T09:30:00Z',
            'gym': {'id': 'g1', 'name': 'Iron Gym'},
          }),
        ],
        'pagination': {
          'count': 1,
          'page': 1,
          'page_size': 20,
          'has_next': false,
          'has_previous': false,
        },
      };

      final posts = parseProfilePosts(raw);

      expect(posts, hasLength(1));
      expect(posts.single.repostedByUsername, 'sam');
      expect(posts.single.repostedAt, '2026-01-06T09:30:00Z');
      expect(posts.single.repostGym?['name'], 'Iron Gym');
      expect(posts.single.gymTagName, 'Iron Gym');
      expect(hasNextPage(raw), isFalse);
    });

    test('gym null on a reposts row is tolerated', () {
      final posts = parseProfilePosts({
        'success': true,
        'data': [
          postRow({
            'reposted_by': {'username': 'sam'},
            'reposted_at': null,
            'gym': null,
          }),
        ],
      });

      expect(posts.single.repostedByUsername, 'sam');
      expect(posts.single.repostGym, isNull);
    });

    test('malformed rows are skipped, valid rows survive', () {
      final posts = parseProfilePosts({
        'success': true,
        'data': [
          {'id': ''},
          'not a map',
          postRow({'id': 'p2'}),
        ],
      });

      expect(posts.map((p) => p.id), ['p2']);
    });
  });
}
