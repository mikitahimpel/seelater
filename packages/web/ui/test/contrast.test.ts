// @vitest-environment node
/// <reference types="node" />
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import * as DesignTokens from "@seelater/config-design-tokens/design-tokens";
import { describe, expect, it } from "vitest";

const css = readFileSync(fileURLToPath(new URL("../src/styles.css", import.meta.url)), "utf8");

const declarations = (selector: ":root" | ".dark"): ReadonlyMap<string, string> => {
  const block = new RegExp(`^${selector.replace(".", "\\.")} \\{([^}]*)\\}`, "m").exec(css)?.[1];
  if (block === undefined) throw new Error(`no ${selector} block in styles.css`);
  return new Map(
    [...block.matchAll(/--([\w-]+):\s*([^;]+);/g)].map(([, name, value]) => [
      name ?? "",
      value?.trim() ?? "",
    ]),
  );
};

const isColorName = (name: string): name is DesignTokens.ColorName => name in DesignTokens.colors;

const hexChannel = (channel: number): string => Math.round(channel).toString(16).padStart(2, "0");

// A translucent fill as drawn on the page.
const overPage = (rgba: string, scheme: DesignTokens.Scheme): string => {
  const page = DesignTokens.colors.background[scheme];
  const [r = 0, g = 0, b = 0, alpha = 1] = (rgba.match(/[\d.]+/g) ?? []).map(Number);
  const mix = (value: number, i: number) =>
    hexChannel(value * alpha + Number.parseInt(page.slice(i, i + 2), 16) * (1 - alpha));
  return `#${mix(r, 1)}${mix(g, 3)}${mix(b, 5)}`;
};

// A kit colour is its own #rrggbb, or an alias of a shared token resolved for the scheme.
const resolve = (value: string, scheme: DesignTokens.Scheme): string | undefined => {
  if (/^#[0-9a-f]{6}$/i.test(value)) return value;
  const shared = /^var\(--sl-color-([\w-]+)\)$/.exec(value)?.[1];
  if (shared === undefined || !isColorName(shared)) return undefined;
  const color = DesignTokens.colors[shared][scheme];
  return color.startsWith("rgba") ? overPage(color, scheme) : color;
};

const tokens = (selector: ":root" | ".dark"): ReadonlyMap<string, string> => {
  const scheme: DesignTokens.Scheme = selector === ".dark" ? "dark" : "light";
  const merged = new Map(declarations(":root"));
  if (selector === ".dark")
    for (const [name, value] of declarations(".dark")) merged.set(name, value);
  const resolved = new Map<string, string>();
  for (const [name, value] of merged) {
    const hex = resolve(value, scheme);
    if (hex !== undefined) resolved.set(name, hex);
  }
  return resolved;
};

const luminance = (hex: string): number => {
  const [r = 0, g = 0, b = 0] = [1, 3, 5].map((i) => {
    const c = Number.parseInt(hex.slice(i, i + 2), 16) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};

const contrast = (a: string, b: string): number => {
  const [high, low] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return ((high ?? 0) + 0.05) / ((low ?? 0) + 0.05);
};

const textPairs: ReadonlyArray<readonly [text: string, backgrounds: ReadonlyArray<string>]> = [
  [
    "foreground",
    ["background", "surface", "sunken", "pressed", "row-selected-from", "row-selected-to"],
  ],
  [
    "muted-foreground",
    ["background", "surface", "sunken", "row-selected-from", "row-selected-to", "raised-to"],
  ],
  ["raised-foreground", ["raised-from", "raised-to", "raised-hover-from", "raised-active"]],
  [
    "key-primary-foreground",
    ["key-primary-from", "key-primary-to", "key-primary-hover-to", "key-primary-active"],
  ],
  ["foreground", ["key-from", "key-to"]],
  ["destructive", ["background", "surface"]],
  ["destructive-foreground", ["destructive"]],
];

const markPairs: ReadonlyArray<readonly [mark: string, backgrounds: ReadonlyArray<string>]> = [
  ["signal", ["background", "surface", "row-selected-from"]],
];

describe.each([
  ["light", ":root"],
  ["dark", ".dark"],
] as const)("%s theme contrast", (_, selector) => {
  const theme = tokens(selector);
  const value = (name: string) => {
    const hex = theme.get(name);
    if (hex === undefined) throw new Error(`${selector} has no hex token --${name}`);
    return hex;
  };

  it.each(textPairs.flatMap(([text, backgrounds]) => backgrounds.map((bg) => [text, bg] as const)))(
    "text --%s on --%s is at least 4.5:1",
    (text, bg) => {
      expect(contrast(value(text), value(bg))).toBeGreaterThanOrEqual(4.5);
    },
  );

  it.each(markPairs.flatMap(([mark, backgrounds]) => backgrounds.map((bg) => [mark, bg] as const)))(
    "mark --%s on --%s is at least 3:1",
    (mark, bg) => {
      expect(contrast(value(mark), value(bg))).toBeGreaterThanOrEqual(3);
    },
  );
});

describe("contrast", () => {
  it("matches the WCAG reference values", () => {
    expect(contrast("#000000", "#ffffff")).toBeCloseTo(21, 5);
    expect(contrast("#777777", "#ffffff")).toBeCloseTo(4.48, 2);
  });
});
