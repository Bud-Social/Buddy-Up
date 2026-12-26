import { describe, expect, it } from 'vitest';
import { ADMIN_MIN_WIDTH, isAdminDeviceAllowed } from '../adminDevice';

const IPHONE =
  'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1';
const ANDROID_PHONE =
  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0 Mobile Safari/537.36';
const ANDROID_TABLET =
  'Mozilla/5.0 (Linux; Android 13; SM-X700) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0 Safari/537.36';
const IPAD_DESKTOP_MODE =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15';
const WINDOWS_CHROME =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0 Safari/537.36';
const MAC_SAFARI =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15';
const CHROMEBOOK =
  'Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0 Safari/537.36';

function signals(userAgent: string, width = 1440, maxTouchPoints = 0) {
  return { userAgent, width, maxTouchPoints };
}

describe('isAdminDeviceAllowed', () => {
  it('rejects phones', () => {
    expect(isAdminDeviceAllowed(signals(IPHONE, 390))).toBe(false);
    expect(isAdminDeviceAllowed(signals(ANDROID_PHONE, 412))).toBe(false);
  });

  it('rejects tablets', () => {
    expect(isAdminDeviceAllowed(signals(ANDROID_TABLET, 800))).toBe(false);
    // iPadOS 13+ pretends to be a Mac but still reports touch points.
    expect(isAdminDeviceAllowed(signals(IPAD_DESKTOP_MODE, 1024, 5))).toBe(false);
  });

  it('allows laptops and desktops', () => {
    expect(isAdminDeviceAllowed(signals(WINDOWS_CHROME))).toBe(true);
    expect(isAdminDeviceAllowed(signals(MAC_SAFARI))).toBe(true);
    expect(isAdminDeviceAllowed(signals(CHROMEBOOK))).toBe(true);
    // Touch-screen laptop: desktop UA, touch points > 1 but not Macintosh.
    expect(isAdminDeviceAllowed(signals(WINDOWS_CHROME, 1440, 10))).toBe(true);
  });

  it('rejects narrow windows below the minimum width', () => {
    expect(isAdminDeviceAllowed(signals(WINDOWS_CHROME, ADMIN_MIN_WIDTH - 1))).toBe(false);
    expect(isAdminDeviceAllowed(signals(WINDOWS_CHROME, ADMIN_MIN_WIDTH))).toBe(true);
  });

  it('is safe without a browser user agent', () => {
    expect(isAdminDeviceAllowed(signals('', 1440))).toBe(true);
  });
});
