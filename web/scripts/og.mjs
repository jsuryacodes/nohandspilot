// Renders public/og.png (1200×630, the link preview) from the site's own font, colours and mark: npm run og
import { readFileSync } from 'node:fs';
import { chromium } from '@playwright/test';

const root = new URL('..', import.meta.url);
const font = readFileSync(new URL('src/fonts/commissioner.woff2', root)).toString('base64');
// the outline mark (src/desktop/draw.tsx): on pink ground the icon's own pink tongue would disappear
const mark =
  '<svg viewBox="0 0 36 30"><rect x="1.75" y="1.75" width="32.5" height="26.5" rx="7" fill="none" stroke="#2b0511" stroke-width="3.5"/><path d="M10.5 2h15v9.5a7.5 7.5 0 0 1-15 0Z" fill="#2b0511"/></svg>';
const tick =
  '<svg viewBox="0 0 26 26"><path d="M4 14l6.5 7L22 5" fill="none" stroke="#2b0511" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';

const html = `<!doctype html><meta charset="utf-8"><style>
@font-face { font-family: Commissioner; src: url(data:font/woff2;base64,${font}); font-weight: 100 900; }
* { margin: 0; box-sizing: border-box; }
body { width: 1200px; height: 630px; background: #2b0511; color: #2b0511; font: 500 30px/1.25 Commissioner; -webkit-font-smoothing: antialiased; }
main { height: 548px; padding: 46px 62px 0; background: #ff8fa6; border-radius: 0 0 76px 76px; }
.top { display: flex; align-items: center; gap: 18px; font-size: 33px; }
.top svg { width: 58px; }
.loud { font-weight: 900; font-variation-settings: 'FLAR' 100, 'VOLM' 100; }
.quiet { font-weight: 200; }
.top span { margin-left: auto; }
.say { display: flex; flex-wrap: wrap; gap: 10px; margin: 44px -20px 0; font-size: 86px; line-height: .98; letter-spacing: -.028em; }
.part { padding: 8px 20px 18px; border-radius: 14px 14px 34px 34px; background: #ffb3c2; }
.done { background: #5fe3b1; }
.hands { display: flex; align-items: center; gap: 8px; margin-top: 12px; font-size: 24px; font-weight: 600; letter-spacing: 0; line-height: 1; height: 38px; }
.hands svg { width: 30px; }
kbd { display: grid; place-items: center; min-width: 38px; height: 38px; padding: 0 9px; border: 2.5px solid; border-bottom-width: 5px; border-radius: 9px 9px 12px 12px; font: 600 21px/1 system-ui; }
</style>
<main>
  <div class="top">${mark}<b class="loud">No Hands Pilot</b><span>Use your Mac without touching it.</span></div>
  <div class="say">
    <div class="part done"><b class="loud">open Chrome</b><div class="hands">${tick}Google Chrome</div></div>
    <div class="part done"><b class="loud">new tab</b><div class="hands">${tick}<kbd>⌘</kbd><kbd>T</kbd></div></div>
    <div class="part"><span class="quiet">and</span> <b class="loud">search for Docker</b><div class="hands"><kbd>⌘</kbd><kbd>L</kbd>types “Docker”<kbd>↩</kbd></div></div>
  </div>
</main>`;

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 630 } });
await page.setContent(html);
await page.evaluate(() => document.fonts.ready);
await page.screenshot({ path: new URL('public/og.png', root).pathname });
await browser.close();
console.log('public/og.png');
