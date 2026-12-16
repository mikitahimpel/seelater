import { readFileSync } from "node:fs";
import * as Path from "node:path";
import { describe, expect, it } from "vitest";

const html = readFileSync(Path.resolve(import.meta.dirname, "../index.html"), "utf8");

const meta = (attribute: "property" | "name", key: string): string | undefined => {
  const tag = html.match(new RegExp(`<meta\\s+${attribute}="${key}"\\s+content="([^"]*)"`));
  return tag?.[1];
};

describe("web app share card", () => {
  it("shares the landing's image", () => {
    expect(meta("property", "og:image")).toBe("https://seelater.link/og.png");
    expect(meta("name", "twitter:image")).toBe("https://seelater.link/og.png");
    expect(meta("property", "og:image:width")).toBe("1200");
    expect(meta("property", "og:image:height")).toBe("630");
    expect(meta("property", "og:image:alt")).toMatch(/SeeLater/);
  });

  it("describes the page", () => {
    expect(meta("property", "og:type")).toBe("website");
    expect(meta("property", "og:url")).toBe("https://app.seelater.link/");
    expect(meta("property", "og:title")).toBe("SeeLater");
    expect(meta("property", "og:description")).toBeTruthy();
    expect(meta("name", "twitter:card")).toBe("summary_large_image");
  });
});
