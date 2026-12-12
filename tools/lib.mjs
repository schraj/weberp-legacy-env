// Shared by the browser scripts: find Playwright, open a page, log in, save page text and screenshots.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

export const ENV_DIR = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
export const BASE = process.env.WEBERP_BASE_URL || 'http://127.0.0.1:18490';

// Playwright comes from tools/node_modules (npm install in tools/), or from the folder named in
// WEBERP_PLAYWRIGHT_DIR (a node_modules folder that already holds playwright).
async function loadPlaywright() {
  if (process.env.WEBERP_PLAYWRIGHT_DIR) {
    const require = createRequire(path.join(path.resolve(process.env.WEBERP_PLAYWRIGHT_DIR), '/'));
    return require('playwright');
  }
  return import('playwright');
}

export async function open(outDir) {
  fs.mkdirSync(outDir, { recursive: true });
  const { chromium } = await loadPlaywright();
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  page.on('dialog', (d) => d.accept());
  let n = 0;
  const shot = async (name) => {
    n += 1;
    const base = path.join(outDir, `${String(n).padStart(2, '0')}-${name}`);
    const text = page.url() + '\n\n' + (await page.innerText('body'));
    fs.writeFileSync(base + '.txt', text);
    await page.screenshot({ path: base + '.png', fullPage: true });
    return text;
  };
  const login = async () => {
    await page.goto(BASE + '/index.php');
    // the company <select> is hidden behind a styled picker, so set it directly
    await page.selectOption('select[name="CompanyNameField"]', 'weberp', { force: true });
    await page.fill('input[name="UserNameEntryField"]', 'admin');
    await page.fill('input[name="Password"]', 'weberp-admin1');
    await page.click('[name="SubmitUser"]');
    await page.waitForLoadState('load');
    const text = await shot('after-login');
    if (!/Logout|Log ?out|Main Menu|Sales/i.test(text)) throw new Error('login did not reach the menu');
  };
  return { browser, page, shot, login };
}
