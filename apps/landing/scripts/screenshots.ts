// Captures the built landing (`pnpm build` first) at desktop and phone widths, in light and dark.
// Usage: node scripts/screenshots.ts <out-dir>
// SEELATER_LANDING_LOCALE (ru, pl) opens / with a browser in that language, so the page's own
// language choice sends it to that language's page.
// Each picture is the whole page. Chromium comes from `pnpm exec playwright install chromium`.
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { chromium } from "playwright";
import { preview } from "vite";

type Viewport = { readonly name: string; readonly width: number; readonly height: number };

const VIEWPORTS: ReadonlyArray<Viewport> = [
  { name: "desktop", width: 1440, height: 900 },
  // iPhone 16 Pro in CSS pixels.
  { name: "phone", width: 402, height: 874 },
];
const SCHEMES = ["light", "dark"] as const;
// Phone pictures at the phone's pixel density, desktop at 1x to keep the files small.
const PHONE_SCALE = 2;

const outDir = resolve(process.argv[2] ?? "screenshots");
const locale = process.env["SEELATER_LANDING_LOCALE"] || undefined;
mkdirSync(outDir, { recursive: true });

const server = await preview({ preview: { port: 0, host: "127.0.0.1" } });
const url = server.resolvedUrls?.local[0];
if (url === undefined) throw new Error("vite preview did not report a URL");

const browser = await chromium.launch();
try {
  for (const viewport of VIEWPORTS) {
    for (const colorScheme of SCHEMES) {
      const page = await browser.newPage({
        viewport: { width: viewport.width, height: viewport.height },
        deviceScaleFactor: viewport.name === "phone" ? PHONE_SCALE : 1,
        colorScheme,
        ...(locale === undefined ? {} : { locale }),
      });
      await page.goto(url, { waitUntil: "networkidle" });
      // Scroll-driven reveals settle where they are scrolled to, so pass every section first.
      const total = await page.evaluate(() => document.documentElement.scrollHeight);
      for (let top = 0; top < total; top += viewport.height / 2) {
        await page.evaluate((y) => window.scrollTo({ top: y, behavior: "instant" }), top);
        await page.waitForTimeout(60);
      }
      await page.evaluate(() => window.scrollTo({ top: 0, behavior: "instant" }));
      await page.waitForTimeout(800);
      // A full-page picture doesn't scroll, so lazy images would stay empty: load them now.
      await page.locator("img[loading=lazy]").evaluateAll((images) => {
        for (const image of images) image.setAttribute("loading", "eager");
      });
      await page.waitForLoadState("networkidle");
      const file = join(outDir, `landing-${colorScheme}-${viewport.name}.png`);
      await page.screenshot({ path: file, fullPage: true });
      console.log(file);
      await page.close();
    }
  }
} finally {
  await browser.close();
  await server.close();
}
