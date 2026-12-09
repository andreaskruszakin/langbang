// Exports the icons from the geometry inside picker.html, so the picker, the files and the app
// never drift. Run: node Docs/langbang/icons/build.mjs
//   Docs/langbang/icons/<direction>/   every direction, as drawn in the picker
//   LangBang/Resources/Assets.xcassets/Icons/   the picked direction, flattened for Xcode
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

// Direction A, picked 08-12-2026.
const PICKED = 'bang';
// The art spans about 2 to 22 on the grid. The app's assets crop to that box and draw it at 24pt,
// so the tab bar, which uses an asset's own size, gets glyphs as large as SF Symbols'.
const APP_BOX = '1.75 1.75 20.5 20.5';
// A word card's drawing (w_*) is drawn to the edge of the grid and shown large, so it keeps the whole grid.
const ART_BOX = '0 0 24 24';

const here = dirname(fileURLToPath(import.meta.url));
const html = readFileSync(join(here, 'picker.html'), 'utf8');
const source = html.match(/<script id="glyphs">([\s\S]*?)<\/script>/)[1];
const sandbox = { module: { exports: {} } };
vm.runInNewContext(source, sandbox);
const I = sandbox.module.exports;
const names = Object.keys(I.ICONS);

for (const kind of Object.keys(I.DIRECTIONS)) {
  const dir = join(here, I.DIRECTIONS[kind].folder);
  mkdirSync(dir, { recursive: true });
  for (const name of names) writeFileSync(join(dir, `${name}.svg`), I.svg(name, kind, I.defaults(kind), 24) + '\n');
}

const json = (o) => JSON.stringify(o, null, 2) + '\n';
const catalog = join(here, '../../../LangBang/Resources/Assets.xcassets/Icons');
mkdirSync(catalog, { recursive: true });
writeFileSync(join(catalog, 'Contents.json'), json({ info: { author: 'xcode', version: 1 } }));
for (const name of names) {
  const set = join(catalog, `icon-${name}.imageset`);
  mkdirSync(set, { recursive: true });
  writeFileSync(join(set, `icon-${name}.svg`), I.flatSvg(name, PICKED, I.defaults(PICKED), name.startsWith('w_') ? ART_BOX : APP_BOX) + '\n');
  writeFileSync(join(set, 'Contents.json'), json({
    images: [{ filename: `icon-${name}.svg`, idiom: 'universal' }],
    info: { author: 'xcode', version: 1 },
    properties: { 'preserves-vector-representation': true, 'template-rendering-intent': 'template' },
  }));
}
console.log(`${names.length} icons per direction; ${PICKED} flattened into ${catalog}`);
