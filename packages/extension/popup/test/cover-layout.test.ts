import type * as Link from "@seelater/contracts-domain/link";
import { describe, expect, it } from "vitest";
import * as CoverLayout from "../src/cover-layout.ts";

const plain = "https://images.example.com/plain.png";

const cover = (fields: Partial<Link.Cover>): Link.Cover =>
  ({
    url: "https://images.example.com/a.jpg",
    width: 800,
    height: 600,
    kind: "photo",
    edgeColor: null,
    ...fields,
  }) as Link.Cover;

describe("cover layout", () => {
  it("rejects a picture under 200 px wide or wider than 3:1", () => {
    expect(CoverLayout.accepts(cover({ width: 199, height: 199 }))).toBe(false);
    expect(CoverLayout.accepts(cover({ width: 900, height: 299 }))).toBe(false);
    expect(CoverLayout.accepts(cover({ width: 300, height: 901 }))).toBe(false);
    expect(CoverLayout.accepts(cover({ width: 900, height: 300 }))).toBe(true);
    expect(CoverLayout.accepts(cover({ width: 200, height: 200 }))).toBe(true);
    expect(CoverLayout.accepts(cover({ width: null, height: null }))).toBe(true);
  });

  it("fills a photo, shows a card whole on its edge colour, and shrinks a logo by frame", () => {
    expect(CoverLayout.source(cover({}), null, "thumbnail")).toMatchObject({
      mode: "fill",
      scale: 1,
    });
    expect(
      CoverLayout.source(cover({ kind: "card", edgeColor: "#112233" }), null, "card"),
    ).toMatchObject({ mode: "inset", edgeColor: "#112233", scale: 0.88 });
    expect(CoverLayout.source(cover({ kind: "logo" }), null, "thumbnail")?.scale).toBe(0.6);
    expect(CoverLayout.source(cover({ kind: "logo" }), null, "card")?.scale).toBe(0.4);
  });

  it("is the well when the cover is rejected, and the plain picture when there is no cover", () => {
    expect(CoverLayout.source(cover({ width: 100, height: 100 }), plain, "card")).toBeNull();
    expect(CoverLayout.source(null, null, "card")).toBeNull();
    expect(CoverLayout.source(null, plain, "card")).toMatchObject({ url: plain, mode: "fill" });
  });
});
