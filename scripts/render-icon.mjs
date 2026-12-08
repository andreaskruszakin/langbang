// Renders the app icon's pictures from the look Andreas picked on 08-12-2026,
// Docs/langbang/icon/bangs-picked-2026-12-08.svg, which stays the one source: two bangs, ! and ¡,
// pressed together top to tail. Run it after any change to that file, then rebuild.
//
//   scripts/render-icon.sh            (installs Playwright once, then runs this file)
//
// It writes, at 1024 x 1024:
//   LangBang/Resources/AppIcon.icon/Assets/ground.png  the oxblood wash and the red glow, full bleed
//   LangBang/Resources/AppIcon.icon/Assets/mark.png    the two bangs, red and grainy on transparent,
//                                                      so the system adds its own glass and light
//   Docs/langbang/icon/AppIcon-1024.png                the flat icon, for docs and previews
// and, at 600 x 600 (200 points at 3x):
//   LangBang/Resources/Assets.xcassets/LaunchMark.imageset/launch-mark.png
//                                                      the bangs with their gloss on transparent, shown
//                                                      by the launch screen and the in-app preloader
// Chromium draws the SVG because its filters (grain, blur) come out wrong in sips.

import { mkdirSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = new URL("../", import.meta.url);
const require = createRequire(`${process.env.PLAYWRIGHT_DIR ?? process.cwd()}/`);
const { chromium } = require("playwright");

const source = await readFile(new URL("Docs/langbang/icon/bangs-picked-2026-12-08.svg", root), "utf8");
const SIZE = 1024;

// The clipped group's children, in order: the wash, the glow, the bangs, the gloss. The system draws
// its own specular on the glass layer, so the picked gloss only goes into the flat picture.
const pictures = {
  "LangBang/Resources/AppIcon.icon/Assets/ground.png": { keep: [0, 1], transparent: false },
  "LangBang/Resources/AppIcon.icon/Assets/mark.png": { keep: [2], transparent: true },
  "Docs/langbang/icon/AppIcon-1024.png": { keep: [0, 1, 2, 3], transparent: false },
  "LangBang/Resources/Assets.xcassets/LaunchMark.imageset/launch-mark.png": { keep: [2, 3], transparent: true, size: 600 },
};

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: SIZE, height: SIZE }, deviceScaleFactor: 1 });
  for (const [path, { keep, transparent, size = SIZE }] of Object.entries(pictures)) {
    await page.setViewportSize({ width: size, height: size });
    await page.setContent(`<style>html,body{margin:0;background:transparent}svg{display:block}</style>${source}`);
    await page.evaluate(({ keep, size }) => {
      const svg = document.querySelector("svg");
      svg.setAttribute("width", size);
      svg.setAttribute("height", size);
      const group = svg.querySelector("g[clip-path]");
      group.removeAttribute("clip-path");
      const parts = [...group.children];
      if (parts.length !== 4) throw new Error(`expected 4 parts in the picked SVG, found ${parts.length}`);
      parts.forEach((part, index) => { if (!keep.includes(index)) part.remove(); });
    }, { keep, size });
    const file = fileURLToPath(new URL(path, root));
    mkdirSync(dirname(file), { recursive: true });
    await page.locator("svg").screenshot({ path: file, omitBackground: transparent });
    console.log(`wrote ${path}`);
  }
} finally {
  await browser.close();
}
