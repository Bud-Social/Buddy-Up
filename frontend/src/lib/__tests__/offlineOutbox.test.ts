import { beforeEach, describe, expect, it } from 'vitest';
import {
  clearOutboxForTests,
  enqueueOp,
  flushOutbox,
  pendingOps,
  readIdMap,
  type OutboxSender,
} from '../offlineOutbox';
import { readSnapshot, snapshotKey, writeSnapshot, clearAllSnapshots } from '../offlineSnapshots';

const retryable = () => Object.assign(new Error('offline'), { response: undefined });
const rejected = () => Object.assign(new Error('bad'), { response: { status: 400 } });

beforeEach(async () => {
  localStorage.clear();
  await clearOutboxForTests();
});

describe('offline outbox', () => {
  it('scopes pending ops to the account that created them', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'routine.checkin', method: 'POST', path: '/a/' });
    await enqueueOp({ ownerId: 'u2', kind: 'routine.checkin', method: 'POST', path: '/b/' });

    expect((await pendingOps('u1')).map((op) => op.path)).toEqual(['/a/']);
    expect((await pendingOps('u2')).map((op) => op.path)).toEqual(['/b/']);
    expect(await pendingOps('u3')).toEqual([]);
  });

  it('a dedupe key replaces the earlier op', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'routine.checkin', method: 'POST', path: '/r/1/', dedupeKey: 'k', body: { value: 1 } });
    await enqueueOp({ ownerId: 'u1', kind: 'routine.checkin', method: 'POST', path: '/r/1/', dedupeKey: 'k', body: { skipped: true } });

    const pending = await pendingOps('u1');
    expect(pending).toHaveLength(1);
    expect(pending[0].body).toEqual({ skipped: true });
  });

  it('an update to an unsynced create merges into it', async () => {
    const create = await enqueueOp({ ownerId: 'u1', kind: 'routine.create', method: 'POST', path: '/routines/', tempId: 'client:a', body: { name: 'Run', target: 5 } });
    await enqueueOp({ ownerId: 'u1', kind: 'routine.update', method: 'PATCH', path: '/routines/client:a/', tempId: 'client:a', body: { target: 10 } });

    const pending = await pendingOps('u1');
    expect(pending).toHaveLength(1);
    expect(pending[0].id).toBe(create.id);
    expect(pending[0].body).toEqual({ name: 'Run', target: 10 });
  });

  it('a delete of an unsynced create drops both', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'countdown.create', method: 'POST', path: '/countdowns/', tempId: 'client:x' });
    await enqueueOp({ ownerId: 'u1', kind: 'countdown.delete', method: 'DELETE', path: '/countdowns/client:x/', tempId: 'client:x' });

    expect(await pendingOps('u1')).toEqual([]);
  });

  it('replays in order, resolves placeholder ids and clears the queue', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'routine.create', method: 'POST', path: '/routines/', tempId: 'client:a' });
    await enqueueOp({ ownerId: 'u1', kind: 'routine.checkin', method: 'POST', path: '/routines/client:a/checkin/', body: { routine: 'client:a' } });
    const calls: string[] = [];
    const sender: OutboxSender = async (op) => {
      calls.push(`${op.method} ${op.path}`);
      if (op.path === '/routines/') return { success: true, data: { id: 'server-9' } };
      expect((op.body as { routine: string }).routine).toBe('server-9');
      return { id: 'checkin-1' };
    };

    const result = await flushOutbox('u1', sender);

    expect(result.synced).toBe(2);
    expect(calls).toEqual(['POST /routines/', 'POST /routines/server-9/checkin/']);
    expect(await pendingOps('u1')).toEqual([]);
    expect(readIdMap()).toEqual({});
  });

  it('stops at a retryable failure and keeps the remaining ops', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'a', method: 'POST', path: '/first/' });
    await enqueueOp({ ownerId: 'u1', kind: 'b', method: 'POST', path: '/second/' });
    const sender: OutboxSender = async (op) => {
      if (op.path === '/second/') throw retryable();
      return { id: 'ok' };
    };

    const result = await flushOutbox('u1', sender);

    expect(result.synced).toBe(1);
    expect(result.remaining).toBe(1);
    const pending = await pendingOps('u1');
    expect(pending[0].path).toBe('/second/');
    expect(pending[0].attempts).toBe(1);
  });

  it('drops a payload rejection so the queue cannot wedge', async () => {
    await enqueueOp({ ownerId: 'u1', kind: 'a', method: 'POST', path: '/broken/' });
    await enqueueOp({ ownerId: 'u1', kind: 'b', method: 'POST', path: '/fine/' });
    const sender: OutboxSender = async (op) => {
      if (op.path === '/broken/') throw rejected();
      return { id: 'ok' };
    };

    const result = await flushOutbox('u1', sender);

    expect(result.failed).toBe(1);
    expect(result.synced).toBe(1);
    expect(await pendingOps('u1')).toEqual([]);
  });
});

describe('offline snapshots', () => {
  it('round-trips a list per owner', async () => {
    const key = snapshotKey('routines', 'u1');
    await writeSnapshot(key, [{ id: 'r1' }]);
    expect(await readSnapshot(key)).toEqual([{ id: 'r1' }]);
    expect(await readSnapshot(snapshotKey('routines', 'u2'))).toBeNull();
  });

  it('clears every cached list on logout', async () => {
    await writeSnapshot(snapshotKey('routines', 'u1'), [{ id: 'r1' }]);
    await writeSnapshot(snapshotKey('countdowns', 'u1'), [{ id: 'c1' }]);
    await clearAllSnapshots();
    expect(await readSnapshot(snapshotKey('routines', 'u1'))).toBeNull();
    expect(await readSnapshot(snapshotKey('countdowns', 'u1'))).toBeNull();
  });
describe('offline outbox media', () => {
  it('loads the stored file for the sender and clears the op', async () => {
    await enqueueOp({
      ownerId: 'u1',
      kind: 'routine.highlight',
      method: 'POST',
      path: '/countdowns/routines/r1/highlights/',
      body: { kind: 'photo', client_id: 'c1' },
      mediaId: 'media-1',
    });
    const seen: unknown[] = [];
    const result = await flushOutbox(
      'u1',
      async (op) => {
        seen.push(op);
        return { id: 'hl-1' };
      },
      {
        loadMedia: async (id) => {
          expect(id).toBe('media-1');
          return { blob: new Blob(['bytes'], { type: 'image/jpeg' }), filename: 'photo.jpg' };
        },
      },
    );

    expect(result.synced).toBe(1);
    const sent = seen[0] as { file?: Blob; filename?: string; files?: Array<{ filename: string }> };
    expect(sent.filename).toBe('photo.jpg');
    expect(sent.files).toHaveLength(1);
    expect(await pendingOps('u1')).toEqual([]);
  });

  it('drops the op when its media file is gone instead of sending a broken upload', async () => {
    await enqueueOp({
      ownerId: 'u1',
      kind: 'routine.highlight',
      method: 'POST',
      path: '/countdowns/routines/r1/highlights/',
      body: { kind: 'photo' },
      mediaId: 'missing-1',
    });
    let calls = 0;
    const result = await flushOutbox(
      'u1',
      async () => {
        calls += 1;
        return { id: 'x' };
      },
      { loadMedia: async () => null },
    );

    expect(result.failed).toBe(1);
    expect(calls).toBe(0);
    expect(await pendingOps('u1')).toEqual([]);
  });
});

});
