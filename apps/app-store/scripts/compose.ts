// Composes the App Store pictures from the captures: one PNG per screen, language and display.
// Usage: node scripts/compose.ts [language ...]   (default: every file in messages/)
// Chromium comes from `pnpm exec playwright install chromium`; SF Pro from macOS.
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { basename, join } from "node:path";
import { pathToFileURL } from "node:url";
import { chromium } from "playwright";
import * as ScreenPage from "../src/screen-page.ts";
import * as Bezel from "./bezel.ts";
import * as Paths from "./paths.ts";
import * as Screens from "./screens.ts";

type Message = { readonly eyebrow: string; readonly title: string };
type Messages = Record<Screens.Key, Message>;

const require = createRequire(import.meta.url);
const tokens = readFileSync(require.resolve("@seelater/config-design-tokens/tokens.css"), "utf8");
const sheet = readFileSync(join(Paths.app, "src", "screens.css"), "utf8");
const styles = `${tokens}\n${sheet}`;
// The layout is drawn for the widest display; narrower ones zoom it.
const LAYOUT_WIDTH = 440;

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

function captureFile(key: Screens.Key): string {
  const file = join(Paths.captures, ScreenPage.themeOf(Screens.DIRECTION), `${key}.png`);
  if (!existsSync(file)) throw new Error(`no capture for ${key}: run the capture script first`);
  return file;
}

const bezelUrl = pathToFileURL(Bezel.ensure()).href;
const browser = await chromium.launch();
// Pages are written next to the captures so that file:// pictures load from them.
const pagesDir = join(Paths.cache, "pages");
mkdirSync(pagesDir, { recursive: true });
try {
  for (const language of languages()) {
    const messages = readMessages(language);
    for (const display of Screens.DISPLAYS) {
      const outDir = join(Paths.screenshots, language, display.name);
      rmSync(outDir, { recursive: true, force: true });
      mkdirSync(outDir, { recursive: true });
      const context = await browser.newContext({
        viewport: { width: display.width, height: display.height },
        deviceScaleFactor: Screens.SCALE,
      });
      const tab = await context.newPage();
      for (const [index, key] of Screens.ORDER.entries()) {
        const html = ScreenPage.render({
          direction: Screens.DIRECTION,
          language,
          eyebrow: messages[key].eyebrow,
          title: messages[key].title,
          opening: index === 0,
          zoom: display.width / LAYOUT_WIDTH,
          styles,
          captureUrl: pathToFileURL(captureFile(key)).href,
          bezelUrl,
        });
        const pageFile = join(pagesDir, `${language}-${display.name}-${key}.html`);
        writeFileSync(pageFile, html);
        await tab.goto(pathToFileURL(pageFile).href, { waitUntil: "load" });
        const number = String(index + 1).padStart(2, "0");
        const file = join(outDir, `${number}-${key}.png`);
        // App Store Connect refuses pictures with an alpha channel; the page is opaque.
        await tab.screenshot({ path: file, omitBackground: false });
        console.log(file);
      }
      await context.close();
    }
  }
} finally {
  await browser.close();
}
