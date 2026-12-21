"""A Redis outage must not become an auth outage.

These tests fake a Redis connection error and assert the cache behaves like an
empty cache instead of raising -- which is what kept DRF throttling from 500ing
the login endpoint.
"""

from unittest.mock import patch

from django.test import SimpleTestCase
from redis.exceptions import ConnectionError as RedisConnectionError

from common.cache import ResilientRedisCache

PARENT = 'django.core.cache.backends.redis.RedisCache'


class ResilientRedisCacheTests(SimpleTestCase):
    def setUp(self):
        self.cache = ResilientRedisCache('redis://localhost:1/0', {})

    def test_get_falls_back_to_the_default(self):
        with patch(f'{PARENT}.get', side_effect=RedisConnectionError('down')):
            self.assertEqual(self.cache.get('key', 'fallback'), 'fallback')

    def test_set_reports_failure_without_raising(self):
        with patch(f'{PARENT}.set', side_effect=RedisConnectionError('down')):
            self.assertFalse(self.cache.set('key', 'value'))

    def test_add_reports_free_so_replay_guards_do_not_block(self):
        with patch(f'{PARENT}.add', side_effect=RedisConnectionError('down')):
            self.assertTrue(self.cache.add('key', 'value'))

    def test_incr_returns_the_delta(self):
        with patch(f'{PARENT}.incr', side_effect=RedisConnectionError('down')):
            self.assertEqual(self.cache.incr('key', 2), 2)

    def test_delete_and_touch_report_failure(self):
        with patch(f'{PARENT}.delete', side_effect=RedisConnectionError('down')):
            self.assertFalse(self.cache.delete('key'))
        with patch(f'{PARENT}.touch', side_effect=RedisConnectionError('down')):
            self.assertFalse(self.cache.touch('key'))

    def test_a_healthy_redis_is_still_used(self):
        with patch(f'{PARENT}.get', return_value='value') as get:
            self.assertEqual(self.cache.get('key'), 'value')
            get.assert_called_once()
