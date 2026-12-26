import 'package:buddy_up_flutter/core/offline/outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('OutboxStore', () {
    test('scopes pending ops to the account that created them', () async {
      final store = OutboxStore();
      await store.add(
        ownerId: 'u1',
        kind: 'routine.checkin',
        method: 'POST',
        path: '/a/',
      );
      await store.add(
        ownerId: 'u2',
        kind: 'routine.checkin',
        method: 'POST',
        path: '/b/',
      );

      expect((await store.pending('u1')).single.path, '/a/');
      expect((await store.pending('u2')).single.path, '/b/');
      expect(await store.pending('u3'), isEmpty);
    });

    test('replays oldest first', () async {
      final store = OutboxStore();
      await store.add(
        ownerId: 'u1',
        kind: 'a',
        method: 'POST',
        path: '/first/',
      );
      await store.add(
        ownerId: 'u1',
        kind: 'b',
        method: 'POST',
        path: '/second/',
      );

      final pending = await store.pending('u1');
      expect(pending.map((op) => op.path), ['/first/', '/second/']);
    });

    test('a dedupe key replaces the earlier op instead of stacking', () async {
      final store = OutboxStore();
      await store.add(
        ownerId: 'u1',
        kind: 'routine.checkin',
        method: 'POST',
        path: '/routine/1/checkin/',
        dedupeKey: 'routine.checkin:1:2026-12-23',
        body: const {'value': 1},
      );
      await store.add(
        ownerId: 'u1',
        kind: 'routine.checkin',
        method: 'POST',
        path: '/routine/1/checkin/',
        dedupeKey: 'routine.checkin:1:2026-12-23',
        body: const {'skipped': true},
      );

      final pending = await store.pending('u1');
      expect(pending, hasLength(1));
      expect(pending.single.body, const {'skipped': true});
    });

    test('an update to an unsynced create merges into the create', () async {
      final store = OutboxStore();
      final create = await store.add(
        ownerId: 'u1',
        kind: 'routine.create',
        method: 'POST',
        path: '/routines/',
        tempId: 'client:abc',
        body: const {'name': 'Run', 'target': 5},
      );
      await store.add(
        ownerId: 'u1',
        kind: 'routine.update',
        method: 'PATCH',
        path: '/routines/client:abc/',
        tempId: 'client:abc',
        body: const {'target': 10},
      );

      final pending = await store.pending('u1');
      expect(pending, hasLength(1));
      expect(pending.single.id, create.id);
      expect(pending.single.body, const {'name': 'Run', 'target': 10});
    });

    test('a delete of an unsynced create drops both ops', () async {
      final store = OutboxStore();
      await store.add(
        ownerId: 'u1',
        kind: 'countdown.create',
        method: 'POST',
        path: '/countdowns/',
        tempId: 'client:xyz',
      );
      await store.add(
        ownerId: 'u1',
        kind: 'countdown.delete',
        method: 'DELETE',
        path: '/countdowns/client:xyz/',
        tempId: 'client:xyz',
      );

      expect(await store.pending('u1'), isEmpty);
    });

    test('corrupt storage is empty, not a crash', () async {
      SharedPreferences.setMockInitialValues({'offline.outbox.v1': 'not-json'});
      final store = OutboxStore();
      expect(await store.all(), isEmpty);
    });

    test('remembers the server id behind a local placeholder', () async {
      final store = OutboxStore();
      await store.mapId('client:abc', 'server-1');
      expect(await store.idMap(), {'client:abc': 'server-1'});
    });
    test('media file references round-trip through storage', () async {
      final store = OutboxStore();
      await store.add(
        ownerId: 'u1',
        kind: 'routine.highlight',
        method: 'POST',
        path: '/highlights/',
        filePath: '/docs/offline_media/abc-photo.jpg',
        filename: 'photo.jpg',
      );

      final op = (await store.pending('u1')).single;
      expect(op.filePath, '/docs/offline_media/abc-photo.jpg');
      expect(op.filename, 'photo.jpg');
    });
  });
}
