// Composes the App Store pictures from the captures: the set is drawn as one strip of frames,
// then cut into one PNG per frame, for every language and display.
// Usage: node scripts/compose.ts [language ...]   (default: every file in messages/)
// Chromium comes from `pnpm exec playwright install chromium`; SF Pro and SF Mono from macOS.
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { basename, join } from "node:path";
import { pathToFileURL } from "node:url";
import { chromium, type Page } from "playwright";
import * as StripLayout from "../src/strip-layout.ts";
import * as StripPage from "../src/strip-page.ts";
import * as Bezel from "./bezel.ts";
import * as Paths from "./paths.ts";
import * as Screens from "./screens.ts";

type Message = { readonly eyebrow: string; readonly title: string };
type Messages = Record<Screens.Frame, Message>;

const require = createRequire(import.meta.url);
const tokens = readFileSync(require.resolve("@seelater/config-design-tokens/tokens.css"), "utf8");
const sheet = readFileSync(join(Paths.app, "src", "strip.css"), "utf8");
const styles = `${tokens}\n${sheet}`;
const SYSTEM_FONTS = "/System/Library/Fonts";
const ICON = join(Paths.repo, "apps/ios/App/Assets.xcassets/AppIcon.appiconset/icon.png");
const DOCS_SCREENSHOTS = join(Paths.repo, "docs/screenshots");

function fileUrl(file: string): string {
  if (!existsSync(file)) throw new Error(`missing ${file}`);
  return pathToFileURL(file).href;
}

function languages(): ReadonlyArray<string> {
  const requested = process.argv.slice(2);
  if (requested.length > 0) return requested;
  return readdirSync(Paths.messages)
    .filter((file) => file.endsWith(".json"))
    .map((file) => basename(file, ".json"));
}

function readMessages(language: string): Messages {
  return JSON.parse(readFileSync(join(Paths.messages, `${language}.json`), "utf8")) as Messages;
}

function captureUrl(key: string): string {
  const file = join(Paths.captures, Screens.THEME, `${key}.png`);
  if (!existsSync(file)) throw new Error(`no capture for ${key}: run the capture script first`);
  return pathToFileURL(file).href;
}

const assets: StripPage.Assets = {
  capture: captureUrl,
  bezel: fileUrl(Bezel.ensure()),
  icon: fileUrl(ICON),
  docs: (file) => fileUrl(join(DOCS_SCREENSHOTS, file)),
  fontText: fileUrl(join(SYSTEM_FONTS, "SFNS.ttf")),
  fontMono: fileUrl(join(SYSTEM_FONTS, "SFNSMono.ttf")),
};

function objects(): string {
  const kit = StripPage.makeKit(assets);
  return Screens.FRAMES.flatMap((frame, index) => {
    const at = (dx: number): number => index * Screens.FRAME_WIDTH + dx;
    return StripLayout.LAYOUTS[frame](kit, at);
  }).join("\n");
}

// One headline size for every frame: a line wider than the frame's text column is an error,
// to be fixed by a shorter headline, never by a smaller size.
async function checkHeadlines(tab: Page, language: string): Promise<void> {
  const overflowing = await tab.$$eval("header", (headers) =>
    headers
      .filter((header) => {
        const title = header.querySelector("h1");
        return title !== null && title.scrollWidth > header.clientWidth;
      })
      .map((header) => header.querySelector("h1")?.textContent ?? ""),
  );
  if (overflowing.length > 0) {
    throw new Error(`${language}: headlines too wide: ${overflowing.join(" | ")}`);
  }
}

const browser = await chromium.launch();
// Pages are written to the cache so that file:// pictures load from them.
const pagesDir = join(Paths.cache, "pages");
mkdirSync(pagesDir, { recursive: true });
try {
  for (const language of languages()) {
    const messages = readMessages(language);
    for (const display of Screens.DISPLAYS) {
      const zoom = display.width / Screens.FRAME_WIDTH;
      const html = StripPage.render({
        language,
        frameWidth: Screens.FRAME_WIDTH,
        frameHeight: Screens.FRAME_HEIGHT,
        zoom,
        styles,
        assets,
        headers: Screens.FRAMES.map((frame) => messages[frame]),
        objects: objects(),
      });
      const pageFile = join(pagesDir, `${language}-${display.name}.html`);
      writeFileSync(pageFile, html);
      const context = await browser.newContext({
        viewport: { width: display.width * Screens.FRAMES.length, height: display.height },
        deviceScaleFactor: Screens.SCALE,
      });
      const tab = await context.newPage();
      await tab.goto(pathToFileURL(pageFile).href, { waitUntil: "load" });
      // Runs in the page, where the globals rule does not apply; a string keeps it out of lint.
      await tab.evaluate("document.fonts.ready");
      await checkHeadlines(tab, language);
      const outDir = join(Paths.screenshots, language, display.name);
      rmSync(outDir, { recursive: true, force: true });
      mkdirSync(outDir, { recursive: true });
      for (const [index, frame] of Screens.FRAMES.entries()) {
        const number = String(index + 1).padStart(2, "0");
        const file = join(outDir, `${number}-${frame}.png`);
        const clip = {
          x: index * display.width,
          y: 0,
          width: display.width,
          height: display.height,
        };
        // App Store Connect refuses pictures with an alpha channel; the strip is opaque.
        await tab.screenshot({ path: file, clip, omitBackground: false });
        console.log(file);
      }
      await context.close();
    }
  }
} finally {
  await browser.close();
}
