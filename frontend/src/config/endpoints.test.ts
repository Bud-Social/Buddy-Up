import { describe, expect, it } from 'vitest';

import { isConnectionError, nextBase, resolveBaseUrls } from './endpoints';

describe('resolveBaseUrls', () => {
  it('keeps the primary first and appends the fallback', () => {
    expect(resolveBaseUrls('https://a.example/api', 'https://b.example/api', 'http://localhost'))
      .toEqual(['https://a.example/api', 'https://b.example/api']);
  });

  it('falls back when the primary is missing', () => {
    expect(resolveBaseUrls(undefined, 'https://b.example/api', 'http://localhost'))
      .toEqual(['http://localhost', 'https://b.example/api']);
  });

  it('trims trailing slashes and collapses duplicates', () => {
    expect(resolveBaseUrls('https://a.example/api/', 'https://a.example/api', 'http://localhost'))
      .toEqual(['https://a.example/api']);
  });

  it('with no secondary there is exactly one candidate', () => {
    expect(resolveBaseUrls('https://a.example/api', '', 'http://localhost'))
      .toEqual(['https://a.example/api']);
  });
});

describe('nextBase', () => {
  const candidates = ['https://a', 'https://b'];

  it('returns the first untried candidate', () => {
    expect(nextBase(candidates, ['https://a'])).toBe('https://b');
  });

  it('returns null once everything was tried', () => {
    expect(nextBase(candidates, ['https://a', 'https://b'])).toBeNull();
  });
});

describe('isConnectionError', () => {
  it('is true only when nothing answered', () => {
    expect(isConnectionError({ code: 'ERR_NETWORK', message: 'Network Error' })).toBe(true);
    expect(isConnectionError({ code: 'ECONNABORTED', message: 'timeout' })).toBe(true);
  });

  it('is false for any HTTP answer', () => {
    expect(isConnectionError({ response: { status: 500 }, message: 'boom' })).toBe(false);
    expect(isConnectionError({ response: { status: 401 } })).toBe(false);
  });

  it('is false for unrelated values', () => {
    expect(isConnectionError(null)).toBe(false);
    expect(isConnectionError(new Error('validation'))).toBe(false);
  });
});
