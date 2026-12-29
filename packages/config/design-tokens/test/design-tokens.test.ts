import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import * as Tokens from "../src/design-tokens.ts";
import * as TokensCss from "../src/tokens-css.ts";

const TEXT_CONTRAST = 4.5;
const MARK_CONTRAST = 3;

const luminance = (hex: string): number => {
  const [r = 0, g = 0, b = 0] = [1, 3, 5].map((i) => {
    const channel = Number.parseInt(hex.slice(i, i + 2), 16) / 255;
    return channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};

const contrast = (a: string, b: string): number => {
  const [high = 0, low = 0] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (high + 0.05) / (low + 0.05);
};

const backgrounds: ReadonlyArray<Tokens.ColorName> = [
  "background",
  "background-grouped",
  "surface",
  "surface-raised",
];

const textPairs: ReadonlyArray<readonly [Tokens.ColorName, Tokens.ColorName]> = [
  ...backgrounds.map((bg) => ["label", bg] as const),
  ...backgrounds.map((bg) => ["label-secondary", bg] as const),
  ["destructive", "background"],
  ["destructive", "surface"],
  ["on-destructive", "destructive"],
];

const markPairs: ReadonlyArray<readonly [Tokens.ColorName, Tokens.ColorName]> = backgrounds.map(
  (bg) => ["copper", bg] as const,
);

describe("tokens.css", () => {
  it("is written from design-tokens.ts", () => {
    // oxfmt rewraps the file after writing, so compare the declarations, not the line breaks.
    const collapse = (css: string) => css.replaceAll(/\s+/g, " ").trim();
    const written = readFileSync(new URL("../tokens.css", import.meta.url), "utf8");
    expect(collapse(written)).toBe(collapse(TokensCss.render()));
  });
});

describe.each(["light", "dark"] as const)("%s contrast", (scheme) => {
  const value = (name: Tokens.ColorName) => Tokens.colors[name][scheme];

  it.each(textPairs)("text %s on %s is at least 4.5:1", (text, bg) => {
    expect(contrast(value(text), value(bg))).toBeGreaterThanOrEqual(TEXT_CONTRAST);
  });

  it.each(markPairs)("mark %s on %s is at least 3:1", (mark, bg) => {
    expect(contrast(value(mark), value(bg))).toBeGreaterThanOrEqual(MARK_CONTRAST);
  });
});
