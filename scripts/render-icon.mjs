// scripts/render-icon.sh uses the original Bang silhouette for both Icon Composer
// layers, the opaque App Store preview, the reminder thumbnail and the launch mark.
import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const root = new URL("../", import.meta.url);
const require = createRequire(`${process.env.PLAYWRIGHT_DIR ?? process.cwd()}/`);
const { chromium } = require("playwright");

const source = await readFile(new URL("Docs/langbang/icon/bangs-picked-2026-12-08.svg", root), "utf8");
const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  await page.setContent(`<style>body{margin:0}canvas{display:block}</style>${source}`);
  const layers = await page.evaluate(async () => {
    const size = 1024;
    const layer = (side = size, alpha = true) => {
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = side;
      return canvas.getContext("2d", { willReadFrequently: true, alpha });
    };
    const svg = document.querySelector("svg");
    svg.replaceChildren(document.querySelector("#mp > g"));
    svg.setAttribute("width", size);
    svg.setAttribute("height", size);
    const image = new Image();
    image.src = `data:image/svg+xml,${encodeURIComponent(new XMLSerializer().serializeToString(svg))}`;
    await image.decode();

    // Sample the same edges at three scales: crisp silhouette, dispersion and
    // broad transmitted light. Only the ground carries light outside the mark.
    function mask(radius) {
      const ctx = layer();
      ctx.filter = `blur(${radius}px)`;
      ctx.drawImage(image, 0, 0);
      const data = ctx.getImageData(0, 0, size, size).data;
      return (x, y) => x < 0 || x >= size || y < 0 || y >= size ? 0 : data[4 * (y * size + x) + 3] / 255;
    }
    const edge = mask(0), soft = mask(12), wash = mask(44);
    const ground = layer(), mark = layer();
    const base = ground.createImageData(size, size), face = mark.createImageData(size, size);
    let seed = 57;
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const i = (y * size + x) * 4;
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        const grain = seed / 2 ** 32 - 0.5;
        // Freeze the bright crest of the swipe. Only the ground carries the long
        // tails, so the Icon Composer foreground stays sharp at notification size.
        const u = (x - 512) / 420 + 0.5;
        const v = (y - 512) / 600 + 0.5;
        const wave = v - 0.48 + 0.105 * Math.sin(5 * u + 1.54);
        const focus = Math.exp(-wave * wave * 19);
        const pane = u * 11 + 0.38 * focus + 0.154;
        const rib = Math.sin((pane - Math.floor(pane) - 0.5) * 4.2);
        const filament = 0.5 + 0.5 * Math.cos(31 * u + wave * 2 + 2.88);
        const ray = wave + 0.055 * rib;
        const channel = shift => Math.exp(-24 * (ray + shift) ** 2) * (0.38 + 0.62 * filament);
        const hot = channel(0.09), cold = channel(-0.09);
        const red = soft(x + 15, y - 4), blue = soft(x - 15, y + 4);
        const light = wash(x, y);
        const redTail = wash(x + 27, y - 76), blueTail = wash(x - 27, y - 76);
        // Pull only the coloured edges down, so the exclamation dots stay separate.
        let warm = 0, cool = 0;
        for (let dy = 12; dy < 192; dy += 12) {
          const fringe = soft(x + 12, y - dy) - soft(x - 12, y - dy);
          const weight = (1 - dy / 192) ** 2;
          warm += Math.max(0, fringe) * weight;
          cool += Math.max(0, -fringe) * weight;
        }
        const r = 103 * red + (54 + 31 * rib) * redTail + 33 * warm + light * 150 * hot;
        const b = 123 * blue + (54 - 31 * rib) * blueTail + 38 * cool + light * 157 * cold;
        const mist = 5 + light * (24 + grain * 10 + focus * 26);
        base.data.set([mist + r, mist + 0.29 * r + 0.49 * b, mist + b + 1, 255], i);
        if (!edge(x, y)) continue;
        const glint = 0.5 + 0.5 * Math.cos(y * 0.013 + x * 0.017);
        const ice = 152 + 48 * glint + 24 * filament + 16 * rib + grain * 12;
        const split = red - blue;
        face.data.set([ice + 134 * split + 154 * hot, ice - 68 * Math.abs(split) + 126 * channel(0),
                       ice - 122 * split + 21 + 149 * cold, 255 * edge(x, y)], i);
      }
    }
    ground.putImageData(base, 0, 0);
    mark.putImageData(face, 0, 0);
    const flat = layer();
    flat.drawImage(ground.canvas, 0, 0);
    flat.drawImage(mark.canvas, 0, 0);
    document.body.replaceChildren();
    function png(source, side) {
      const transparent = source === mark;
      const ctx = layer(side, transparent);
      ctx.imageSmoothingQuality = "high";
      ctx.drawImage(source.canvas, 0, 0, side, side);
      const index = document.body.childElementCount;
      document.body.append(ctx.canvas);
      return { index, transparent };
    }
    return {
      "LangBang/Resources/AppIcon.icon/Assets/ground.png": png(ground, size),
      "LangBang/Resources/AppIcon.icon/Assets/mark.png": png(mark, size),
      "Docs/langbang/icon/AppIcon-1024.png": png(flat, size),
      "LangBang/Resources/Assets.xcassets/AppIconArt.imageset/app-icon-art.png": png(flat, 192),
      "LangBang/Resources/Assets.xcassets/LaunchMark.imageset/launch-mark.png": png(mark, 960),
    };
  });
  for (const [path, { index, transparent }] of Object.entries(layers)) {
    // Chromium exports an RGB PNG for opaque layers, including the store artwork.
    await page.locator("canvas").nth(index).screenshot({
      path: fileURLToPath(new URL(path, root)), omitBackground: transparent,
    });
  }
} finally {
  await browser.close();
}
