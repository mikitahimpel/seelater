import * as Fs from "node:fs";
import * as Path from "node:path";
import { parse, TYPE, type MessageFormatElement } from "@formatjs/icu-messageformat-parser";
import * as Os from "node:os";
import { build } from "vite";
import { beforeAll, describe, expect, it } from "vitest";

const appDir = Path.resolve(import.meta.dirname, "..");
const html = Fs.readFileSync(Path.join(appDir, "index.html"), "utf8");
const messagesDir = Path.join(appDir, "messages");
const catalogs = new Map(
  Fs.readdirSync(messagesDir)
    .filter((file) => file.endsWith(".json"))
    .map((file) => [
      file.slice(0, -".json".length),
      JSON.parse(Fs.readFileSync(Path.join(messagesDir, file), "utf8")) as Record<string, string>,
    ]),
);
const english = catalogs.get("en")!;
const translations = [...catalogs].filter(([language]) => language !== "en");

// The pages the build writes, one per catalog.
const built = new Map<string, string>();
beforeAll(async () => {
  const outDir = Fs.mkdtempSync(Path.join(Os.tmpdir(), "seelater-landing-"));
  await build({ root: appDir, logLevel: "silent", build: { outDir, emptyOutDir: true } });
  for (const language of catalogs.keys()) {
    const page = language === "en" ? "index.html" : Path.join(language, "index.html");
    built.set(language, Fs.readFileSync(Path.join(outDir, page), "utf8"));
  }
  Fs.rmSync(outDir, { recursive: true });
}, 60_000);

/** The words of every marked element and attribute, in page order. */
const markedWords = (page: string): Array<string> => {
  const words: Array<string> = [];
  for (const match of page.matchAll(/<(\w+)\b([^>]*)>([\s\S]*?)<\/\1\s*>/g)) {
    const [, , attributes = "", inner = ""] = match;
    if (/\sdata-i18n="/.test(attributes)) {
      words.push(
        inner
          .replace(/<[^>]+>/g, "")
          .replace(/\s+/g, " ")
          .trim(),
      );
    }
  }
  for (const match of page.matchAll(/<[^>]*data-i18n-attr="([^"]*)"[^>]*>/g)) {
    for (const pair of (match[1] ?? "").split(";")) {
      const name = pair.split("=")[0] ?? "";
      words.push(new RegExp(`\\s${name}=("[^"]*"|'[^']*')`).exec(match[0])?.[1] ?? "");
    }
  }
  return words;
};

// The checks of the web app's catalog test, kept here on purpose: the landing shares no code.
const argumentsOf = (message: string): ReadonlyArray<string> => {
  const names = new Set<string>();
  const walk = (elements: ReadonlyArray<MessageFormatElement>): void => {
    for (const element of elements) {
      if ("value" in element && element.type !== TYPE.literal) {
        names.add(String(element.value));
      }
      if (element.type === TYPE.plural || element.type === TYPE.select) {
        for (const option of Object.values(element.options)) walk(option.value);
      }
    }
  };
  walk(parse(message, { ignoreTag: true }));
  return [...names].toSorted();
};

const pluralsOf = (message: string) =>
  parse(message, { ignoreTag: true }).flatMap((element) =>
    element.type === TYPE.plural ? [Object.keys(element.options)] : [],
  );

// Words that stay as they are on every page.
const names =
  /^(SeeLater|Claude|iPhone|Mac|Zen|Firefox|Safari|search_links|app\.seelater\.link\/mcp|[\d\s·/:.]+)$/;

const VISIBLE = ["aria-label", "alt", "title", "placeholder"];
const DESCRIBED_META = ["description", "og:description", "og:image:alt"];

/** Text and attributes a reader meets that are neither marked for translation nor English on purpose. */
const unmarked = (page: string): Array<string> => {
  const found: Array<string> = [];
  const tokens = page.split(
    /(<!--[\s\S]*?-->|<script\b[\s\S]*?<\/script\s*>|<style\b[\s\S]*?<\/style\s*>|<svg\b[\s\S]*?<\/svg\s*>|<[^>]+>)/,
  );
  const stack: Array<{ readonly marked: boolean }> = [];
  for (const token of tokens) {
    if (/^<(!--|script|style|svg)/i.test(token)) continue;
    if (token.startsWith("</")) {
      stack.pop();
      continue;
    }
    if (token.startsWith("<!")) continue;
    if (token.startsWith("<")) {
      const name = /^<([\w-]+)/.exec(token)?.[1]?.toLowerCase() ?? "";
      const translatedAttributes = /data-i18n-attr="([^"]*)"/.exec(token)?.[1] ?? "";
      for (const attribute of VISIBLE) {
        const value = new RegExp(`\\s${attribute}="([^"]*)"`).exec(token)?.[1];
        const marked = translatedAttributes.includes(`${attribute}=`);
        if (value !== undefined && /\p{L}{2,}/u.test(value) && !names.test(value) && !marked) {
          found.push(`${attribute}="${value}"`);
        }
      }
      const meta = /\s(?:name|property)="([^"]+)"/.exec(token)?.[1];
      if (name === "meta" && meta !== undefined && DESCRIBED_META.includes(meta)) {
        if (!translatedAttributes.includes("content=")) found.push(`<meta ${meta}>`);
      }
      const inside = stack.at(-1)?.marked ?? false;
      const marked = inside || /\sdata-i18n="|\slang="en"/.test(token);
      if (
        !["meta", "link", "img", "br", "input", "source", "hr"].includes(name) &&
        !token.endsWith("/>")
      ) {
        stack.push({ marked });
      }
      continue;
    }
    const text = token.replace(/\s+/g, " ").trim();
    if (!/\p{L}/u.test(text) || names.test(text) || (stack.at(-1)?.marked ?? false)) continue;
    found.push(text);
  }
  return found;
};

describe("landing catalogs", () => {
  it("has English and the translations", () => {
    expect([...catalogs.keys()]).toEqual(["en", "pl", "ru"]);
  });

  describe.each(translations)("%s", (language, catalog) => {
    it("has exactly the English keys, every one filled in", () => {
      const missing = Object.keys(english).filter((key) => !(key in catalog));
      const extra = Object.keys(catalog).filter((key) => !(key in english));
      const empty = Object.entries(catalog).filter(([, text]) => text.trim() === "");
      expect({ missing, extra, empty }).toEqual({ missing: [], extra: [], empty: [] });
    });

    it("keeps the placeholders of each English message", () => {
      const mismatched = Object.entries(english).filter(
        ([key, message]) =>
          JSON.stringify(argumentsOf(message)) !== JSON.stringify(argumentsOf(catalog[key] ?? "")),
      );
      expect(mismatched.map(([key]) => key)).toEqual([]);
    });

    it("gives each plural every form the language needs", () => {
      const needed = new Intl.PluralRules(language).resolvedOptions().pluralCategories;
      const short = Object.entries(catalog).filter(([, message]) =>
        pluralsOf(message).some((forms) => needed.some((form) => !forms.includes(form))),
      );
      expect(short.map(([key]) => key)).toEqual([]);
    });
  });
});

describe("landing page in every language", () => {
  it("marks every word a reader meets, or keeps it English on purpose", () => {
    expect(unmarked(html)).toEqual([]);
  });

  it("finds unmarked text and attributes", () => {
    const sample =
      '<p>Hello</p><p lang="en">Demo</p><b data-i18n="x">Hi</b><a aria-label="Open">→</a>';
    expect(unmarked(sample)).toEqual(["Hello", 'aria-label="Open"']);
  });

  it("builds English from the catalog, word for word the page's own text", () => {
    expect(markedWords(built.get("en")!)).toEqual(markedWords(html));
    const marked = [...html.matchAll(/data-i18n="([^"]+)"/g)].map((match) => match[1]!);
    expect(marked.filter((key) => !(key in english))).toEqual([]);
  });

  it.each(translations)(
    "builds %s with its words, address and the other pages",
    (language, catalog) => {
      const page = built.get(language)!;
      expect(page).toContain(`<html lang="${language}"`);
      expect(page).toContain(`<link rel="canonical" href="https://seelater.link/${language}/" />`);
      for (const other of catalogs.keys()) expect(page).toContain(`hreflang="${other}"`);
      expect(page).toContain('hreflang="x-default" href="https://seelater.link/"');
      expect(page).toMatch(new RegExp(`data-language="${language}" aria-current="page"`));
      for (const key of ["hero.lead", "inbox.lead", "privacy.page", "meta.title"]) {
        expect(page).toContain(catalog[key]);
        expect(page).not.toContain(english[key]);
      }
      const forms = /data-forms='([^']+)'/.exec(page)?.[1] ?? "{}";
      expect(Object.keys(JSON.parse(forms) as object).toSorted()).toEqual(
        new Intl.PluralRules(language).resolvedOptions().pluralCategories.toSorted(),
      );
    },
  );

  it("builds the English page at / with the language links", () => {
    const page = built.get("en")!;
    expect(page).toContain('<html lang="en"');
    expect(page).toContain('<link rel="canonical" href="https://seelater.link/" />');
    expect(page).toMatch(/data-language="en" aria-current="page">English</);
    expect(page).toMatch(/data-language="ru"[^>]*>Русский</);
  });
});
