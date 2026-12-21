import { chromium } from '@playwright/test';
import { execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync } from 'node:fs';

const BASE = 'http://localhost:3002';
const OUT = '/tmp/tour-flutter';
mkdirSync(OUT, { recursive: true });
const PY = '/home/peter/Desktop/Buddy-Up/backend/venv/bin/python';
const browser = await chromium.launch({ executablePath: '/home/peter/.cache/ms-playwright/chromium-1254/chrome-linux64/chrome' });

/** Wait until the content area stops changing (a spinner never settles, a loaded list does). */
async function waitForStable(page, { maxMs = 30000, interval = 2500, stableChecks = 3 } = {}) {
  const clip = { x: 280, y: 110, width: 1150, height: 770 };
  const started = Date.now();
  let previous = null;
  let stable = 0;
  let changed = false;
  while (Date.now() - started < maxMs) {
    const hash = createHash('md5').update(await page.screenshot({ clip })).digest('hex');
    if (previous !== null) {
      if (hash === previous) {
        stable += 1;
        if (changed && stable >= stableChecks) return true;
      } else {
        stable = 0;
        changed = true;
      }
    }
    previous = hash;
    await page.waitForTimeout(interval);
  }
  return false;
}

async function login(page) {
  await page.goto(BASE, { waitUntil: 'networkidle', timeout: 120000 });
  await page.waitForTimeout(7000);
  await page.mouse.click(720, 314);
  await page.keyboard.type('demo_coach_aria@example.com', { delay: 10 });
  await page.mouse.click(720, 378);
  await page.keyboard.type('DemoPass123!', { delay: 10 });
  await page.mouse.click(720, 543);
  await page.waitForTimeout(12000);
  const otp = execSync(`${PY} /tmp/plant_otp.py demo_coach_aria@example.com`).toString().trim();
  await page.mouse.click(207, 426);
  await page.keyboard.type(otp, { delay: 60 });
  await page.waitForTimeout(14000);
}

// Sign in once, off camera.
const authContext = await browser.newContext({ viewport: { width: 1440, height: 900 } });
const authPage = await authContext.newPage();
await login(authPage);
console.log('auth', authPage.url());
const storage = await authContext.storageState();
await authContext.close();

const context = await browser.newContext({
  viewport: { width: 1440, height: 900 },
  storageState: storage,
  recordVideo: { dir: '/tmp/nav-flutter-2', size: { width: 1440, height: 900 } },
});
const page = await context.newPage();
const ROUTES = [
  ['feed', '/#/feed'], ['marketplace', '/#/marketplace'], ['buddies', '/#/buddies/find'],
  ['wallet', '/#/wallet'], ['sessions', '/#/sessions'], ['communities', '/#/communities'],
  ['routines', '/#/routines'], ['countdowns', '/#/countdowns'], ['activities', '/#/activities'],
  ['gyms', '/#/gyms'], ['trainers', '/#/trainers'], ['analytics', '/#/analytics'],
];
for (const [name, route] of ROUTES) {
  await page.goto(BASE + route, { waitUntil: 'domcontentloaded', timeout: 30000 }).catch(() => {});
  const settled = await waitForStable(page);
  await page.screenshot({ path: `${OUT}/${name}.png` });
  console.log(settled ? 'settled' : 'timeout', name);
  await page.mouse.wheel(0, 240).catch(() => {});
  await page.waitForTimeout(1200);
}
await context.close();
await browser.close();
