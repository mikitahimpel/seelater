// Records a scroll-through video of the built page: the pointer leans the hero's well, a click
// rings it, then the page scrolls with the wheel and rests on each scene long enough to play it.
// Usage: node scripts/record.ts <out-dir>   (build first). Writes landing-<scheme>-<size>.webm.
import { mkdirSync, renameSync } from "node:fs";
import { join, resolve } from "node:path";
import { chromium, type Page } from "playwright";
import { preview } from "vite";

type Size = { readonly name: string; readonly width: number; readonly height: number };

const SIZES: ReadonlyArray<Size> = [
  { name: "desktop", width: 1440, height: 900 },
  { name: "phone", width: 390, height: 844 },
];
const SCHEMES = ["dark", "light"] as const;
// Pixels per wheel tick and the pause between ticks make a smooth, readable scroll.
const WHEEL_STEP = 60;
const WHEEL_PAUSE_MS = 16;
const SCENE_IDS = ["inbox", "done", "open-now", "search", "claude", "devices", "privacy"];
const SCENE_REST_MS = 6500;

const scrollTo = async (page: Page, selector: string): Promise<void> => {
  const target = await page.evaluate((query) => {
    const element = document.querySelector(query);
    if (element === null) return 0;
    const rect = element.getBoundingClientRect();
    return rect.top + window.scrollY - Math.max(72, (window.innerHeight - rect.height) / 2);
  }, selector);
  for (;;) {
    const current = await page.evaluate(() => window.scrollY);
    const delta = target - current;
    if (Math.abs(delta) < 4) return;
    await page.mouse.wheel(0, Math.sign(delta) * Math.min(WHEEL_STEP, Math.abs(delta)));
    await page.waitForTimeout(WHEEL_PAUSE_MS);
  }
};

const outDir = resolve(process.argv[2] ?? "videos");
mkdirSync(outDir, { recursive: true });
const server = await preview({ preview: { port: 0, host: "127.0.0.1" } });
const url = server.resolvedUrls?.local[0];
if (url === undefined) throw new Error("vite preview did not report a URL");
const browser = await chromium.launch();
try {
  for (const size of SIZES) {
    for (const colorScheme of SCHEMES) {
      const context = await browser.newContext({
        viewport: { width: size.width, height: size.height },
        colorScheme,
        recordVideo: { dir: outDir, size: { width: size.width, height: size.height } },
      });
      const page = await context.newPage();
      await page.goto(url, { waitUntil: "networkidle" });
      await page.waitForTimeout(1500);
      const well = await page.locator(".hero-well").boundingBox();
      if (well !== null) {
        const cx = well.x + well.width / 2;
        const cy = well.y + well.height / 2;
        await page.mouse.move(cx - 300, cy - 200, { steps: 20 });
        await page.mouse.move(cx + 300, cy + 200, { steps: 40 });
        await page.mouse.move(cx, cy, { steps: 20 });
        await page.mouse.click(cx, cy);
        await page.waitForTimeout(2200);
      }
      await scrollTo(page, ".phones");
      await page.waitForTimeout(1500);
      for (const id of SCENE_IDS) {
        await scrollTo(page, `#${id} .stage, #${id}`);
        await page.waitForTimeout(SCENE_REST_MS);
      }
      await scrollTo(page, ".closing-well");
      await page.mouse.click(size.width / 2, size.height / 3);
      await page.waitForTimeout(2500);
      const video = page.video();
      await context.close();
      const file = join(outDir, `landing-${colorScheme}-${size.name}.webm`);
      if (video !== null) renameSync(await video.path(), file);
      console.log(file);
    }
  }
} finally {
  await browser.close();
  await server.close();
}
