"""Stories are moments: excluded from feed lists, likable via the
messaging story-like endpoint, and author_data carries followed_by_viewer
so the app can hide its Follow button for already-followed posters."""
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.feed.models import Post
from apps.profiles.models import FollowRelationship, Profile


def _make(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username.title())
    client = APIClient()
    client.force_authenticate(user)
    return user, profile, client


class MomentFeedAndStoryLikeTests(TestCase):
    def setUp(self):
        self.author_user, self.author, _ = _make('storyauthor')
        self.viewer_user, self.viewer, self.client = _make('storyviewer')
        FollowRelationship.objects.create(follower=self.viewer, followee=self.author)
        self.moment = Post.objects.create(
            author=self.author, post_type='moment', body='gym today',
            visibility='public', moderation_status='clean',
            media_urls=['https://example.com/story.jpg'],
        )
        self.normal = Post.objects.create(
            author=self.author, post_type='photo', body='feed post',
            visibility='public', moderation_status='clean',
            media_urls=['https://example.com/post.jpg'],
        )

    def test_moment_excluded_from_feed_but_carry_followed_flag(self):
        resp = self.client.get('/api/v1/feed/', {'tab': 'following'})
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        ids = [str(p['id']) for p in resp.data['data']]
        self.assertNotIn(str(self.moment.id), ids)
        self.assertIn(str(self.normal.id), ids)
        row = next(p for p in resp.data['data'] if p['id'] == str(self.normal.id))
        self.assertTrue(row['author_data']['followed_by_viewer'])

    def test_story_like_toggles_and_surfaces_in_stories_payload(self):
        url = f'/api/v1/messaging/stories/{self.moment.id}/like/'
        first = self.client.post(url)
        self.assertEqual(first.status_code, status.HTTP_200_OK, first.data)
        self.assertEqual(first.data['data'], {'liked': True, 'like_count': 1})

        stories = self.client.get('/api/v1/messaging/stories/')
        self.assertEqual(stories.status_code, status.HTTP_200_OK, stories.data)
        reel = next(r for r in stories.data['data'] if r['user']['username'] == 'storyauthor')
        story = reel['stories'][0]
        self.assertTrue(story['liked_by_me'])
        self.assertEqual(story['like_count'], 1)

        second = self.client.post(url)
        self.assertEqual(second.data['data'], {'liked': False, 'like_count': 0})

    def test_comment_create_accepts_explicit_null_media_fields(self):
        # The Flutter freezed payload always emits media_url/sticker_pack
        # keys (null for text comments) — that used to 400 every reply.
        resp = self.client.post(
            f'/api/v1/feed/{self.normal.id}/comments/',
            {
                'body': 'nice one',
                'media_type': 'text',
                'media_url': None,
                'sticker_pack': None,
                'parent_id': None,
            },
            format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        comment_id = resp.data['data']['id']

        reply = self.client.post(
            f'/api/v1/feed/{self.normal.id}/comments/',
            {
                'body': 'replying here',
                'media_type': 'text',
                'media_url': None,
                'sticker_pack': None,
                'parent_id': str(comment_id),
            },
            format='json',
        )
        self.assertEqual(reply.status_code, status.HTTP_201_CREATED, reply.data)
        self.assertEqual(str(reply.data['data']['parent_id']), str(comment_id))

    def test_story_created_via_studio_media_stays_out_of_feeds(self):
        # The app's story flow publishes post_type='moment' with structured
        # media[] + studio edit_meta. It must appear in the story strip's
        # source query and in NO feed tab.
        import json

        from apps.feed.models import PostMedia

        author_client = APIClient()
        author_client.force_authenticate(self.author_user)
        media = [{
            'url': 'https://res.cloudinary.com/demo/image/upload/story.png',
            'media_type': 'image',
            'edit_meta': {
                'filter': 'vivid', 'aspect': '9:16', 'your_story': True,
                'text_overlays': [{
                    'text': 'Go!', 'start_ms': 0, 'end_ms': 5000,
                    'x': 50, 'y': 80, 'size': 1.2, 'color': 'white', 'font': 'bold',
                }],
            },
        }]
        resp = author_client.post(
            '/api/v1/feed/create/',
            {
                'post_type': 'moment', 'body': '', 'visibility': 'public',
                'media': json.dumps(media),
            },
            format='multipart',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        story_id = resp.data['data']['id']
        self.assertEqual(resp.data['data']['post_type'], 'moment')
        pm = PostMedia.objects.get(post_id=story_id)
        self.assertEqual(pm.edit_meta.get('filter'), 'vivid')

        for tab in ('for_you', 'following', 'nearby'):
            feed = self.client.get('/api/v1/feed/', {'tab': tab})
            self.assertEqual(feed.status_code, status.HTTP_200_OK, feed.data)
            ids = [str(p['id']) for p in feed.data['data']]
            self.assertNotIn(story_id, ids, f'moment leaked into {tab}')

        # …but it is a story: the strip query (messaging stories view)
        # resolves moments by post_type, which is how the reel finds it.
        from apps.feed.models import Post as FeedPost

        self.assertTrue(
            FeedPost.objects.filter(id=story_id, post_type='moment').exists()
        )
