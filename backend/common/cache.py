"""A Redis cache that degrades instead of taking the site down.

Redis carries the cache, the Celery broker and the Channels layer. When it is
unreachable, Django's ``RedisCache`` raises on every ``get``/``set`` -- and
because DRF throttling counts through the cache, that turns a Redis outage into
a 500 on the login endpoint. A non-essential dependency should not take down
authentication.

This backend keeps Redis as the cache while it is reachable and treats a Redis
error as a cache miss / no-op when it is not. Deliberate trade-off: throttling
*fails open* during an outage (availability over rate limiting; the DB-backed
login lockout still runs). It does not pretend to fix the Celery broker or the
Channels layer -- those still need a real Redis.
"""

from django.core.cache.backends.redis import RedisCache
from redis.exceptions import RedisError


class ResilientRedisCache(RedisCache):
    """``RedisCache`` whose connection errors read as an empty cache."""

    def get(self, key, default=None, version=None):
        try:
            return super().get(key, default, version)
        except RedisError:
            return default

    def set(self, key, value, timeout=None, version=None):
        try:
            return super().set(key, value, timeout, version)
        except RedisError:
            return False

    def add(self, key, value, timeout=None, version=None):
        try:
            return super().add(key, value, timeout, version)
        except RedisError:
            # Callers use add() to detect a replay. A false "already there"
            # would block the operation, so an outage reports "free".
            return True

    def delete(self, key, version=None):
        try:
            return super().delete(key, version)
        except RedisError:
            return False

    def incr(self, key, delta=1, version=None):
        try:
            return super().incr(key, delta, version)
        except RedisError:
            return delta

    def touch(self, key, timeout=None, version=None):
        try:
            return super().touch(key, timeout, version)
        except RedisError:
            return False
