// Exports each direction's icons as 24px SVGs, from the geometry inside picker.html,
// so the picker and the files never drift. Run: node Docs/langbang/icons/build.mjs
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const here = dirname(fileURLToPath(import.meta.url));
const html = readFileSync(join(here, 'picker.html'), 'utf8');
const source = html.match(/<script id="glyphs">([\s\S]*?)<\/script>/)[1];
const sandbox = { module: { exports: {} } };
vm.runInNewContext(source, sandbox);
const I = sandbox.module.exports;

for (const kind of Object.keys(I.DIRECTIONS)) {
  const dir = join(here, I.DIRECTIONS[kind].folder);
  mkdirSync(dir, { recursive: true });
  for (const name of Object.keys(I.ICONS)) {
    writeFileSync(join(dir, `${name}.svg`), I.svg(name, kind, I.defaults(kind), 24) + '\n');
  }
  console.log(`${kind}: ${Object.keys(I.ICONS).length} icons in ${dir}`);
}
