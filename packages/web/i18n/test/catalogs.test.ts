import * as Fs from "node:fs";
import * as Path from "node:path";
import { parse, TYPE, type MessageFormatElement } from "@formatjs/icu-messageformat-parser";
import { describe, expect, it } from "vitest";
import * as Catalogs from "../src/catalogs.ts";

const messagesDir = Path.resolve(import.meta.dirname, "../messages");

const catalogs = new Map(
  Fs.readdirSync(messagesDir)
    .filter((file) => file.endsWith(".json"))
    .map((file) => {
      const text = Fs.readFileSync(Path.join(messagesDir, file), "utf8");
      return [file.slice(0, -".json".length), JSON.parse(text) as Record<string, unknown>] as const;
    }),
);

const source = catalogs.get(Catalogs.sourceLanguage)!;
const translations = [...catalogs.entries()].filter(([language]) => language !== "en");

interface Shape {
  readonly arguments: ReadonlyArray<string>;
  readonly plurals: ReadonlyArray<{ readonly name: string; readonly options: Array<string> }>;
}

// A language may pick a plural or select where English prints the value as it is: they all take
// a value. A date stays a date.
const typeName: Partial<Record<TYPE, string>> = {
  [TYPE.argument]: "value",
  [TYPE.number]: "value",
  [TYPE.select]: "value",
  [TYPE.plural]: "value",
  [TYPE.date]: "date",
  [TYPE.time]: "date",
};

const walk = (
  elements: ReadonlyArray<MessageFormatElement>,
  shape: Shape & {
    arguments: Array<string>;
    plurals: Array<Shape["plurals"][number]>;
  },
): void => {
  for (const element of elements) {
    const kind = typeName[element.type];
    if (kind !== undefined && "value" in element) shape.arguments.push(`${element.value}:${kind}`);
    if (element.type === TYPE.plural) {
      shape.plurals.push({ name: element.value, options: Object.keys(element.options) });
    }
    if (element.type === TYPE.plural || element.type === TYPE.select) {
      for (const option of Object.values(element.options)) walk(option.value, shape);
    }
    if (element.type === TYPE.tag) walk(element.children, shape);
  }
};

const shapeOf = (message: string): Shape => {
  const shape = { arguments: [] as Array<string>, plurals: [] as Array<Shape["plurals"][number]> };
  walk(parse(message, { ignoreTag: true }), shape);
  return { arguments: [...new Set(shape.arguments)].toSorted(), plurals: shape.plurals };
};

describe("message catalogs", () => {
  it("lists every catalog file as a language, English first", () => {
    expect(Catalogs.languages).toEqual([
      "en",
      ...[...catalogs.keys()].filter((language) => language !== "en").toSorted(),
    ]);
    expect(Catalogs.languages).toContain("ru");
    expect(Catalogs.languages).toContain("pl");
  });

  it("parses every English message", () => {
    for (const [key, message] of Object.entries(source)) {
      expect(typeof message, key).toBe("string");
      expect(() => shapeOf(message as string), key).not.toThrow();
    }
  });

  describe.each(translations)("%s", (language, catalog) => {
    it("has exactly the English keys", () => {
      const missing = Object.keys(source).filter((key) => !(key in catalog));
      const extra = Object.keys(catalog).filter((key) => !(key in source));
      expect({ missing, extra }).toEqual({ missing: [], extra: [] });
    });

    it("translates every message", () => {
      const empty = Object.entries(catalog).filter(
        ([, message]) => typeof message !== "string" || message.trim() === "",
      );
      expect(empty.map(([key]) => key)).toEqual([]);
    });

    it("keeps the placeholders of each English message", () => {
      const mismatched = Object.entries(source).flatMap(([key, message]) => {
        const translated = catalog[key];
        if (typeof translated !== "string") return [];
        const expected = shapeOf(message as string).arguments;
        const actual = shapeOf(translated).arguments;
        return JSON.stringify(expected) === JSON.stringify(actual)
          ? []
          : [`${key}: ${actual.join(", ")} (English: ${expected.join(", ")})`];
      });
      expect(mismatched).toEqual([]);
    });

    it("gives each plural every form the language needs", () => {
      const needed = new Intl.PluralRules(language).resolvedOptions().pluralCategories;
      const short = Object.entries(catalog).flatMap(([key, message]) =>
        typeof message !== "string"
          ? []
          : shapeOf(message).plurals.flatMap((plural) => {
              const absent = needed.filter((form) => !plural.options.includes(form));
              return absent.length === 0 ? [] : [`${key} {${plural.name}}: ${absent.join(", ")}`];
            }),
      );
      expect(short).toEqual([]);
    });
  });
});
