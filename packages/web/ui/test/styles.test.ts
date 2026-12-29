// @vitest-environment node
/// <reference types="node" />
import { readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import { compile } from "@tailwindcss/node";
import { describe, expect, it } from "vitest";

const stylesPath = fileURLToPath(new URL("../src/styles.css", import.meta.url));

const build = async (candidates: Array<string>) => {
  const compiler = await compile(await readFile(stylesPath, "utf8"), {
    base: fileURLToPath(new URL("../src", import.meta.url)),
    onDependency: () => {},
  });
  return { compiler, css: compiler.build(candidates) };
};

describe("Tailwind preset", () => {
  it("maps the theme tokens to utilities", async () => {
    const { css } = await build(["bg-background", "text-muted-foreground"]);

    expect(css).toMatch(/\.bg-background\s*{\s*background-color: var\(--background\)/);
    expect(css).toMatch(/\.text-muted-foreground\s*{\s*color: var\(--muted-foreground\)/);
  });

  it("defines the control tokens: heights 32 / 36 / 44, radii 8 / 12, text roles", async () => {
    const { css } = await build([
      "h-control-sm",
      "h-control-md",
      "h-control-lg",
      "rounded-control",
      "rounded-pill",
      "rounded-surface",
      "text-label",
      "text-meta",
    ]);

    expect(css).toMatch(/\.h-control-sm\s*{\s*height: 32px/);
    expect(css).toMatch(/\.h-control-md\s*{\s*height: 36px/);
    expect(css).toMatch(/\.h-control-lg\s*{\s*height: 44px/);
    expect(css).toMatch(/\.rounded-control\s*{\s*border-radius: 8px/);
    expect(css).toMatch(/\.rounded-pill\s*{\s*border-radius: var\(--sl-radius-control\)/);
    expect(css).toMatch(/\.rounded-surface\s*{\s*border-radius: 12px/);
    expect(css).toMatch(
      /\.text-label\s*{[^}]*font-size: 14px[^}]*font-weight: var\(--tw-font-weight, 500\)/,
    );
    expect(css).toMatch(/\.text-meta\s*{[^}]*font-size: 13px/);
  });

  it("grows the hit area of controls to 44px on phones only", async () => {
    const { css } = await build(["hit-area"]);

    expect(css).toMatch(/@media \(width < 40rem\)/);
    expect(css).toContain("height: max(100%, 44px)");
  });

  it("switches dark mode with data-theme and the .dark class, not the OS setting", async () => {
    const { css } = await build(["dark:bg-input/30"]);

    expect(css).toContain(":where(.dark, .dark *)");
    expect(css).toMatch(/:root\[data-theme="dark"\]\s*{[^}]*--sl-color-background:/);
    expect(css).toMatch(/--background: var\(--sl-color-background\)/);
    // The OS setting only decides a page whose head script never ran.
    const systemRules = [...css.matchAll(/prefers-color-scheme: dark\)\s*{\s*([^{]+){/g)];
    for (const [, selector] of systemRules)
      expect(selector?.trim()).toBe(":root:not([data-theme])");
  });

  it("defines the tactile surfaces as utilities with hover and active states", async () => {
    const { css } = await build([
      "tactile-raised",
      "tactile-primary",
      "tactile-sunken",
      "tactile-key",
    ]);

    expect(css).toMatch(/\.tactile-raised\s*{[^}]*background: var\(--raised-from\)/);
    expect(css).not.toMatch(/\.tactile-(raised|primary|key)\s*{[^}]*linear-gradient/);
    expect(css).toMatch(/--raised-from: var\(--sl-color-fill-quaternary\)/);
    expect(css).toMatch(
      /\.tactile-raised\s*{[\s\S]*?&:active:not\(:disabled\)|\.tactile-raised:active/,
    );
    expect(css).toMatch(/\.tactile-raised\s*{[\s\S]*?transform: scale\(var\(--sl-press-scale\)\)/);
  });

  it("uses the system's fonts from the shared tokens and downloads none", async () => {
    const { css } = await build(["font-mono", "font-sans"]);

    expect(css).toMatch(/--sl-font-sans: system-ui/);
    expect(css).toMatch(/--sl-font-mono: ui-monospace/);
    expect(css).toMatch(/\.font-mono\s*{\s*font-family: var\(--sl-font-mono\)/);
    expect(css).not.toContain("@font-face");
    expect(css).not.toMatch(/url\(["']?https?:/);
  });

  it("keeps Tailwind's mobile-first breakpoints", async () => {
    const { css } = await build(["h-10", "sm:h-9"]);

    expect(css).toMatch(/@media \(width >= 40rem\)\s*{\s*\.sm\\:h-9/);
  });

  it("scans the kit's own sources so the app picks up its classes", async () => {
    const { compiler } = await build([]);

    expect(compiler.sources).toContainEqual(expect.objectContaining({ pattern: "./" }));
  });
});
