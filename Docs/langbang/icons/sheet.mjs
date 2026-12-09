// Draws every word drawing (w_*), the card suits and the status icons at 128pt and at 46pt, black on
// white, into one PNG, so a drawing that falls apart at card size shows before it ships.
// Run: PLAYWRIGHT=/path/to/node_modules/playwright node Docs/langbang/icons/sheet.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const pw = require(process.env.PLAYWRIGHT || 'playwright');
const html = readFileSync(join(here, 'picker.html'), 'utf8');
const sandbox = { module: { exports: {} } };
vm.runInNewContext(html.match(/<script id="glyphs">([\s\S]*?)<\/script>/)[1], sandbox);
const I = sandbox.module.exports;

const SUITS = ['food', 'place', 'thing', 'crush', 'quick', 'anime', 'session'];
const STATUSES = ['st1', 'st2', 'st3', 'st4'];
const names = [...Object.keys(I.ICONS).filter((n) => n.startsWith('w_')), ...SUITS, ...STATUSES];
const art = (name, size) => I.flatSvg(name, 'bang', I.defaults('bang'), name.startsWith('w_') ? '0 0 24 24' : '1.75 1.75 20.5 20.5')
  .replace('width="24" height="24"', `width="${size}" height="${size}"`);
const cells = names.map((n) => `<figure><div>${art(n, 128)}${art(n, 46)}</div><figcaption>${n}</figcaption></figure>`).join('');
const page = `<!doctype html><meta charset="utf-8"><style>
  body { margin: 0; padding: 32px; background: #fff; color: #000; font: 14px -apple-system, Inter, sans-serif; }
  main { display: grid; grid-template-columns: repeat(5, 240px); gap: 32px 24px; }
  figure { margin: 0; } div { display: flex; align-items: end; gap: 24px; } figcaption { margin-top: 8px; color: #555; }
</style><main>${cells}</main>`;

const browser = await pw.chromium.launch();
const tab = await browser.newPage({ viewport: { width: 1360, height: 400 }, deviceScaleFactor: 1 });
await tab.setContent(page);
const out = join(here, 'cards-sheet.png');
await tab.screenshot({ path: out, fullPage: true });
await browser.close();
console.log(`${names.length} drawings at 128pt and 46pt in ${out}`);
