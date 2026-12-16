import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { chromium } from "playwright";

const WIDTH = 1200;
const HEIGHT = 630;
const WELL_SIZE = 500;
const WELL_RIGHT = 90;
const STEP_TURN_DEGREES = 7;
const STEP_SIZES = [98, 77.4, 61.2, 48.3, 38.2, 30.2, 23.9] as const;
const CORE_SIZE = 15.7;
const CORNER = 0.22;
const COPPER = "#ff9a55";

const fontFile = fileURLToPath(
  new URL(
    "../node_modules/@fontsource-variable/geist/files/geist-latin-wght-normal.woff2",
    import.meta.url,
  ),
);

const unit = (percent: number): number => (WELL_SIZE * percent) / 100;

const step = (percent: number, index: number): string => {
  const size = unit(percent);
  const offset = (WELL_SIZE - size) / 2;
  const depth = index / STEP_SIZES.length;
  const shade = Math.round(0x20 - (0x20 - 0x0d) * depth);
  const fill = index === 0 ? "url(#plate)" : `rgb(${shade} ${shade + 1} ${shade + 3})`;
  const turn = index * STEP_TURN_DEGREES;
  const center = WELL_SIZE / 2;
  const rect = (extra: string): string =>
    `<rect x="${offset}" y="${offset}" width="${size}" height="${size}" rx="${size * CORNER}" transform="rotate(${turn} ${center} ${center})" ${extra}/>`;
  const warm = 0.1 + 0.55 * depth ** 1.3;
  const rimOpacity = index === 0 ? 0.28 : 0.2 + 0.5 * depth;
  return [
    rect(`fill="${fill}"`),
    rect(`fill="url(#lip)" opacity="${index === 0 ? 0.5 : 0.8}"`),
    rect(`fill="url(#warm)" opacity="${warm}" style="mix-blend-mode: screen"`),
    rect(`fill="none" stroke="${COPPER}" stroke-opacity="${rimOpacity}" stroke-width="1.5"`),
  ].join("");
};

const core = (): string => {
  const size = unit(CORE_SIZE);
  const offset = (WELL_SIZE - size) / 2;
  const center = WELL_SIZE / 2;
  const turn = STEP_SIZES.length * STEP_TURN_DEGREES;
  return [
    `<circle cx="${center}" cy="${center}" r="${size * 1.7}" fill="url(#bloom)" style="mix-blend-mode: screen"/>`,
    `<rect x="${offset}" y="${offset}" width="${size}" height="${size}" rx="${size * CORNER}" transform="rotate(${turn} ${center} ${center})" fill="url(#core)"/>`,
  ].join("");
};

const well = (): string => `
<svg width="${WELL_SIZE}" height="${WELL_SIZE}" viewBox="0 0 ${WELL_SIZE} ${WELL_SIZE}">
  <defs>
    <linearGradient id="plate" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#34363c"/><stop offset="1" stop-color="#16171a"/>
    </linearGradient>
    <linearGradient id="lip" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#000" stop-opacity="0.55"/>
      <stop offset="0.35" stop-color="#000" stop-opacity="0"/>
    </linearGradient>
    <radialGradient id="warm" gradientUnits="userSpaceOnUse" cx="${WELL_SIZE / 2}" cy="${WELL_SIZE / 2}" r="${WELL_SIZE * 0.4}">
      <stop offset="0" stop-color="#ff7a2e" stop-opacity="0.55"/>
      <stop offset="1" stop-color="#ff7a2e" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="bloom">
      <stop offset="0" stop-color="#ff7a2e" stop-opacity="0.85"/>
      <stop offset="1" stop-color="#ff7a2e" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="core" cx="0.5" cy="0.42" r="0.72">
      <stop offset="0" stop-color="#fff6e6"/>
      <stop offset="0.3" stop-color="#ffc483"/>
      <stop offset="0.72" stop-color="#f78a42"/>
      <stop offset="1" stop-color="#e0662a"/>
    </radialGradient>
  </defs>
  ${STEP_SIZES.map(step).join("")}
  ${core()}
</svg>`;

const page = (): string => `<!doctype html>
<html>
<head>
<meta charset="utf-8" />
<style>
@font-face { font-family: "Geist"; src: url("file://${fontFile}") format("woff2"); font-weight: 100 900; }
html, body { margin: 0; width: ${WIDTH}px; height: ${HEIGHT}px; background: #0c0c0d; overflow: hidden; }
body { position: relative; font-family: "Geist", sans-serif; color: #ededed; }
.name { position: absolute; left: 90px; top: 78px; font-size: 40px; font-weight: 600; letter-spacing: -0.02em; }
.title { position: absolute; left: 86px; top: 238px; margin: 0; font-size: 92px; font-weight: 600; line-height: 1; letter-spacing: -0.055em; }
.well { position: absolute; right: ${WELL_RIGHT}px; top: ${(HEIGHT - WELL_SIZE) / 2}px; filter: drop-shadow(0 24px 40px rgb(0 0 0 / 0.5)); }
</style>
</head>
<body>
<div class="name">SeeLater</div>
<h1 class="title">Save it now.<br />See it later.</h1>
<div class="well">${well()}</div>
</body>
</html>`;

const output = resolve(
  process.argv[2] ?? fileURLToPath(new URL("../public/og.png", import.meta.url)),
);
const folder = mkdtempSync(join(tmpdir(), "landing-og-"));
const file = join(folder, "og.html");
writeFileSync(file, page());

const browser = await chromium.launch();
try {
  const tab = await browser.newPage({ viewport: { width: WIDTH, height: HEIGHT } });
  await tab.goto(`file://${file}`);
  await tab.evaluate(() => document.fonts.ready);
  await tab.screenshot({ path: output, clip: { x: 0, y: 0, width: WIDTH, height: HEIGHT } });
  console.log(output);
} finally {
  await browser.close();
}
