// Renders Pilot.app's icon from public/favicon.svg, so the Mac app and the site share one mark: npm run app-icon
// Writes app/Resources/AppIcon.icns on Apple's grid (824 body in a 1024 canvas, soft shadow). The menu-bar icon isn't
// here: the app draws it, because it changes with what Pilot is doing (app/Sources/Pilot/StatusMenu.swift).
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';

const web = fileURLToPath(new URL('..', import.meta.url));
const out = join(web, '../app/Resources/AppIcon.icns');
const svg = readFileSync(join(web, 'public/favicon.svg'), 'utf8');
const small = svg.replace('stroke-width="4.5"', 'stroke-width="5.6"'); // at 16 and 32 px the wave needs more ink

const set = join(mkdtempSync(join(tmpdir(), 'pilot-icon-')), 'AppIcon.iconset');
mkdirSync(set);
const browser = await chromium.launch();
const page = await browser.newPage();
for (const pt of [16, 32, 128, 256, 512])
  for (const scale of [1, 2]) {
    const px = pt * scale;
    await page.setViewportSize({ width: px, height: px });
    await page.setContent(`<!doctype html><style>
      * { margin: 0 }
      body { width: ${px}px; height: ${px}px; display: grid; place-items: center; background: transparent }
      svg { width: ${(px * 824) / 1024}px; filter: drop-shadow(0 ${px * 0.012}px ${px * 0.02}px rgb(0 0 0 / .32)) }
    </style>${px <= 32 ? small : svg}`);
    await page.screenshot({
      path: join(set, `icon_${pt}x${pt}${scale === 2 ? '@2x' : ''}.png`),
      omitBackground: true,
    });
  }
await browser.close();
execFileSync('iconutil', ['-c', 'icns', set, '-o', out]);
console.log(out);
