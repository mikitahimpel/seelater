// The landing in every language of `messages/`: the build writes the page once per catalog, so
// each page is complete without a script and search engines see its own language. English stays
// at `/`, the others at `/<language>/`.
//
// The page marks what to translate:
// - `data-i18n="key"`: the element's one run of text (child tags such as an icon stay);
// - `data-i18n-attr="name=key;name=key"`: attributes (set, or added when missing);
// - `data-i18n-values='{"name": "value"}'`: values for the element's messages;
// - `data-i18n-count="12"`: the count of a plural message, whose forms the page also gets as
//   `data-forms` so a scene can count on in the same language;
// - `data-languages` on an empty element: the build lists a link to each page in it.
import * as Fs from "node:fs";
import * as Path from "node:path";
import { parse, TYPE, type MessageFormatElement } from "@formatjs/icu-messageformat-parser";
import { IntlMessageFormat } from "intl-messageformat";
import type { Plugin } from "vite";

export const sourceLanguage = "en";

export type Catalog = Readonly<Record<string, string>>;

type Values = Record<string, string | number>;

/** Every catalog in `dir`, English first. */
export const readCatalogs = (dir: string): ReadonlyMap<string, Catalog> => {
  const languages = Fs.readdirSync(dir)
    .filter((file) => file.endsWith(".json"))
    .map((file) => file.slice(0, -".json".length))
    .toSorted((a, b) =>
      a === sourceLanguage ? -1 : b === sourceLanguage ? 1 : a.localeCompare(b),
    );
  return new Map(
    languages.map((language) => [
      language,
      JSON.parse(Fs.readFileSync(Path.join(dir, `${language}.json`), "utf8")) as Catalog,
    ]),
  );
};

const escapeText = (text: string): string =>
  text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

const escapeAttribute = (text: string): string => escapeText(text).replaceAll('"', "&quot;");

const unescape = (text: string): string =>
  text
    .replaceAll("&quot;", '"')
    .replaceAll("&#39;", "'")
    .replaceAll("&lt;", "<")
    .replaceAll("&gt;", ">")
    .replaceAll("&amp;", "&");

export const format = (
  language: string,
  catalog: Catalog,
  key: string,
  values: Values = {},
): string => {
  const message = catalog[key];
  if (message === undefined) throw new Error(`messages/${language}.json has no "${key}"`);
  return String(
    new IntlMessageFormat(message, language, undefined, { ignoreTag: true }).format(values),
  );
};

const optionText = (parts: ReadonlyArray<MessageFormatElement>): string =>
  parts
    .map((part) => (part.type === TYPE.literal ? part.value : part.type === TYPE.pound ? "#" : ""))
    .join("");

/** The forms of a message that is one plural, "#" standing for the number. */
export const pluralForms = (message: string): Record<string, string> => {
  const [plural] = parse(message, { ignoreTag: true });
  if (plural?.type !== TYPE.plural) throw new Error(`not a plural message: ${message}`);
  return Object.fromEntries(
    Object.entries(plural.options).map(([form, option]) => [form, optionText(option.value)]),
  );
};

const attributeOf = (tag: string, name: string): string | undefined => {
  const match = new RegExp(`\\s${name}=(?:"([^"]*)"|'([^']*)')`).exec(tag);
  return match === null ? undefined : unescape(match[1] ?? match[2] ?? "");
};

const withAttribute = (tag: string, name: string, value: string): string => {
  const quoted = value.includes('"') ? `'${value.replaceAll("'", "&#39;")}'` : `"${value}"`;
  const existing = new RegExp(`(\\s${name})(?:="[^"]*"|='[^']*')?(?=[\\s/>])`);
  if (existing.test(tag)) return tag.replace(existing, `$1=${quoted}`);
  return tag.replace(/(\s*\/?>)$/, ` ${name}=${quoted}$1`);
};

const valuesOf = (tag: string): Values => {
  const values: Values = JSON.parse(attributeOf(tag, "data-i18n-values") ?? "{}") as Values;
  const count = attributeOf(tag, "data-i18n-count");
  return count === undefined ? values : { ...values, count: Number(count) };
};

/** An opening tag with its translated attributes. */
const translateTag = (tag: string, language: string, catalog: Catalog): string => {
  const values = valuesOf(tag);
  let translated = tag;
  for (const pair of (attributeOf(tag, "data-i18n-attr") ?? "").split(";").filter(Boolean)) {
    const [name = "", key = ""] = pair.split("=");
    translated = withAttribute(
      translated,
      name,
      escapeAttribute(format(language, catalog, key, values)),
    );
  }
  const key = attributeOf(tag, "data-i18n");
  if (key !== undefined && attributeOf(tag, "data-i18n-count") !== undefined) {
    const forms = JSON.stringify(pluralForms(catalog[key] ?? ""));
    translated = withAttribute(translated, "data-forms", escapeText(forms));
  }
  return translated;
};

const VOID = new Set(["meta", "link", "img", "br", "input", "source", "hr", "wbr"]);

// Tags, comments and the bodies of script, style and svg, kept whole; text between them.
const TOKENS =
  /(<!--[\s\S]*?-->|<script\b[\s\S]*?<\/script\s*>|<style\b[\s\S]*?<\/style\s*>|<svg\b[\s\S]*?<\/svg\s*>|<[^>]+>)/;

interface Open {
  readonly name: string;
  readonly key: string | undefined;
  readonly values: Values;
  readonly texts: Array<number>;
}

/** The page's tokens with every marked text run and attribute in `language`. */
const translateTokens = (tokens: Array<string>, language: string, catalog: Catalog): void => {
  const stack: Array<Open> = [];
  const close = (name: string): void => {
    const open = stack.pop();
    if (open === undefined || open.key === undefined) return;
    const runs = open.texts.filter((index) => (tokens[index] ?? "").trim() !== "");
    if (runs.length !== 1) {
      throw new Error(
        `<${name} data-i18n="${open.key}"> needs one run of text, it has ${runs.length}`,
      );
    }
    const index = runs[0]!;
    const text = tokens[index] ?? "";
    const message = escapeText(format(language, catalog, open.key, open.values));
    tokens[index] = text.replace(/^(\s*)[\s\S]*?(\s*)$/, `$1${message}$2`);
  };
  tokens.forEach((token, index) => {
    if (/^<(!--|script|style|svg)/i.test(token)) return;
    if (token.startsWith("</")) return close(token.slice(2, -1).trim());
    if (token.startsWith("<!")) return;
    if (token.startsWith("<")) {
      const name = /^<([\w-]+)/.exec(token)?.[1]?.toLowerCase() ?? "";
      if (token.includes("data-i18n")) tokens[index] = translateTag(token, language, catalog);
      if (VOID.has(name) || token.endsWith("/>")) return;
      stack.push({
        name,
        key: attributeOf(token, "data-i18n"),
        values: valuesOf(token),
        texts: [],
      });
      return;
    }
    stack.at(-1)?.texts.push(index);
  });
};

/** The URL of a language's page, from the page's canonical address. */
export const pageUrl = (canonical: string, language: string): string =>
  language === sourceLanguage ? canonical : new URL(`${language}/`, canonical).href;

const languageName = (language: string): string => {
  const name = new Intl.DisplayNames([language], { type: "language" }).of(language) ?? language;
  return name.charAt(0).toLocaleUpperCase(language) + name.slice(1);
};

const languageLinks = (languages: ReadonlyArray<string>, current: string): string =>
  languages
    .map((language) => {
      const path = language === sourceLanguage ? "/" : `/${language}/`;
      const here = language === current ? ' aria-current="page"' : "";
      return `<a href="${path}" hreflang="${language}" lang="${language}" data-language="${language}"${here}>${escapeText(languageName(language))}</a>`;
    })
    .join("");

/** The built page in `language`: words, `<html lang>`, its own address and the other pages. */
export const translatePage = (
  html: string,
  language: string,
  catalogs: ReadonlyMap<string, Catalog>,
): string => {
  const catalog = catalogs.get(language);
  if (catalog === undefined) throw new Error(`no catalog for ${language}`);
  const tokens = html.split(TOKENS);
  translateTokens(tokens, language, catalog);
  const languages = [...catalogs.keys()];
  const canonical = /<link rel="canonical" href="([^"]+)"/.exec(html)?.[1];
  if (canonical === undefined) throw new Error("the page has no canonical link");
  const here = pageUrl(canonical, language);
  const alternates = [...languages, "x-default"]
    .map((hreflang) => {
      const href = pageUrl(canonical, hreflang === "x-default" ? sourceLanguage : hreflang);
      return `<link rel="alternate" hreflang="${hreflang}" href="${href}" />`;
    })
    .join("\n    ");
  return tokens
    .join("")
    .replace(/<html lang="[^"]*"/, `<html lang="${language}"`)
    .replace(
      /<link rel="canonical" href="[^"]+" \/>/,
      `<link rel="canonical" href="${here}" />\n    ${alternates}`,
    )
    .replace(/(<meta property="og:url" content=")[^"]+"/, `$1${here}"`)
    .replace(
      /(<(\w+)[^>]*\sdata-languages[^>]*>)(<\/\2>)/,
      `$1${languageLinks(languages, language)}$3`,
    );
};

/** Writes `index.html` in English and `<language>/index.html` for every other catalog. */
export const landingLanguages = (messagesDir: string): Plugin => ({
  name: "seelater-landing-languages",
  apply: "build",
  // After the files are written: Vite emits the page late, with its asset names in it.
  writeBundle(options) {
    const outDir = options.dir;
    if (outDir === undefined) return this.error("the build has no output folder");
    const html = Fs.readFileSync(Path.join(outDir, "index.html"), "utf8");
    const catalogs = readCatalogs(messagesDir);
    for (const language of catalogs.keys()) {
      const dir = language === sourceLanguage ? outDir : Path.join(outDir, language);
      Fs.mkdirSync(dir, { recursive: true });
      Fs.writeFileSync(Path.join(dir, "index.html"), translatePage(html, language, catalogs));
    }
  },
});
