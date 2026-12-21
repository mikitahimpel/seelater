import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";

const read = (specifier: string) =>
  readFileSync(createRequire(import.meta.url).resolve(specifier), "utf8");

describe("ext-look", () => {
  it("exports both logo marks as SVG", () => {
    for (const name of ["seelater-mark.svg", "seelater-mark-sm.svg"]) {
      expect(read(`@seelater/ext-look/${name}`)).toContain("<svg");
    }
  });

  it("loads the font in the tokens", () => {
    expect(read("@seelater/ext-look/tokens.css")).toContain("@fontsource-variable/geist");
  });
});
