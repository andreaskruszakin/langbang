// Screenshots the picker once per direction in Chromium and WebKit (WebKit stands in for Safari).
// Run: PLAYWRIGHT=/path/to/node_modules/playwright node Docs/langbang/icons/shoot.mjs
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const pw = require(process.env.PLAYWRIGHT || 'playwright');
const page = pathToFileURL(join(here, 'picker.html')).href;

for (const engine of ['chromium', 'webkit']) {
  const browser = await pw[engine].launch();
  const tab = await browser.newPage({ viewport: { width: 1480, height: 1000 }, deviceScaleFactor: 1 });
  const errors = [];
  tab.on('pageerror', (e) => errors.push(e.message));
  for (const d of ['bang', 'glass', 'sticker']) {
    await tab.goto(`${page}?d=${d}`);
    await tab.waitForSelector('.cell svg');
    await tab.screenshot({ path: join(here, `picker-${d}-${engine}.png`), fullPage: true });
  }
  if (errors.length) console.error(engine, errors);
  await browser.close();
  console.log(`${engine}: done`);
}
