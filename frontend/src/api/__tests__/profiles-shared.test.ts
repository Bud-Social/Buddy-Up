import { beforeEach, describe, expect, it, vi } from 'vitest';
import { apiClient } from '@/api/client';
import { profilesApi } from '@/api/profiles';

vi.mock('@/api/client', () => ({
  apiClient: { get: vi.fn(), post: vi.fn(), patch: vi.fn(), delete: vi.fn() },
}));

const getMock = apiClient.get as unknown as ReturnType<typeof vi.fn>;

const ok = <T,>(data: T, message = 'OK') => ({
  data: {
    success: true,
    data,
    message,
    errors: null,
    pagination: { count: Array.isArray(data) ? data.length : 1 },
  },
});

beforeEach(() => {
  vi.clearAllMocks();
});

describe('profilesApi.getSharedContent', () => {
  it('asks the shared endpoint for the requested kind', async () => {
    getMock.mockResolvedValueOnce(ok([{ id: 'cd-1', display_reason: 'Sobriety' }]));

    const res = await profilesApi.getSharedContent<'countdowns'>('dawn', 'countdowns');

    expect(getMock).toHaveBeenCalledWith('/profiles/dawn/shared/', {
      params: { kind: 'countdowns' },
    });
    expect(res.data).toHaveLength(1);
    expect(res.pagination).toEqual({ count: 1 });
  });

  it('returns the envelope untouched so private profiles stay visible to callers', async () => {
    getMock.mockResolvedValueOnce(ok([], 'This profile is private.'));

    const res = await profilesApi.getSharedContent<'activities'>('dawn', 'activities');

    expect(getMock).toHaveBeenCalledWith('/profiles/dawn/shared/', {
      params: { kind: 'activities' },
    });
    expect(res.message).toBe('This profile is private.');
    expect(res.data).toEqual([]);
  });
});
