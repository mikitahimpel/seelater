import * as Fs from "node:fs";
import * as Path from "node:path";
import vue from "@vitejs/plugin-vue";
import { chromium } from "playwright";
import { createServer } from "vite";

const appDir = Path.resolve(import.meta.dirname, "..");
const outDir = Path.resolve(
  process.env["SEELATER_SCREENSHOT_DIR"] ?? Path.join(appDir, "../../docs/screenshots"),
);
const port = Number(process.env["SEELATER_POPUP_PREVIEW_PORT"] ?? 5191);

const states = [
  "loading",
  "not-paired",
  "rejected",
  "paired",
  "saved",
  "done",
  "saved-all",
  "search",
  "open-now",
] as const;
const themes = ["dark", "light"] as const;
const width = 380;

const server = await createServer({
  configFile: false,
  root: Path.join(appDir, "preview/popup"),
  plugins: [vue()],
  logLevel: "warn",
  server: { host: "127.0.0.1", port, strictPort: true },
});
await server.listen();

const problems: Array<string> = [];
const browser = await chromium.launch();
try {
  Fs.mkdirSync(outDir, { recursive: true });
  for (const theme of themes) {
    const context = await browser.newContext({
      viewport: { width, height: 600 },
      colorScheme: theme,
      deviceScaleFactor: 2,
      reducedMotion: "reduce",
    });
    for (const state of states) {
      const page = await context.newPage();
      await page.goto(`http://127.0.0.1:${port}/#${state}`);
      await page.locator(state === "loading" ? "[data-state=loading]" : ".status").waitFor();
      if (state === "saved-all") await page.locator("button[name=save-all]").click();
      if (state === "open-now") await page.locator("button[name=show-open]").click();
      if (state === "search") await page.locator("input[type=search]").fill("tools");
      if (state === "saved-all" || state === "search" || state === "open-now")
        await page.waitForTimeout(500);
      await page.evaluate("document.fonts.ready");
      const file = `extension-popup-${state}-${theme}.png`;
      const scrollWidth = (await page.evaluate("document.documentElement.scrollWidth")) as number;
      if (scrollWidth > width) problems.push(`${file}: scrollWidth ${scrollWidth} > ${width}`);
      const popup = page.locator(".popup");
      const height = (await popup.boundingBox())?.height ?? 0;
      if (height > 600) problems.push(`${file}: ${height}px tall, a popup is 600 at most`);
      const list = (await page.evaluate(
        `(() => { const it = document.querySelector(".recent"); return it && { sw: it.scrollWidth, cw: it.clientWidth, sh: it.scrollHeight, ch: it.clientHeight }; })()`,
      )) as { sw: number; cw: number; sh: number; ch: number } | null;
      if (list !== null && list.sw > list.cw)
        problems.push(`${file}: the recent list scrolls sideways (${list.sw} > ${list.cw})`);
      const scrolls =
        list !== null && list.sh > list.ch ? `, recent list scrolls ${list.sh - list.ch}px` : "";
      await popup.screenshot({ path: Path.join(outDir, file) });
      console.log(`✓ ${file} (${Math.round(height)}px${scrolls})`);
      await page.close();
    }
    await context.close();
  }
} finally {
  await browser.close();
  await server.close();
}
if (problems.length > 0) {
  console.error(problems.join("\n"));
  process.exitCode = 1;
}
