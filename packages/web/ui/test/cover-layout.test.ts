import { describe, expect, it } from "vitest";
import * as CoverLayout from "../src/cover/cover-layout";

type Row = readonly [CoverLayout.CoverKind | null, CoverLayout.CoverFrame, CoverLayout.Treatment];

const treatments: ReadonlyArray<Row> = [
  [null, "thumbnail", { _tag: "well" }],
  [null, "card", { _tag: "well" }],
  [null, "hero", { _tag: "well" }],
  ["photo", "thumbnail", { _tag: "fill" }],
  ["photo", "card", { _tag: "fill" }],
  ["photo", "hero", { _tag: "fill" }],
  ["card", "thumbnail", { _tag: "siteIcon", share: 0.55 }],
  ["card", "card", { _tag: "fit", inset: 0.06 }],
  ["card", "hero", { _tag: "fit", inset: 0.06 }],
  ["logo", "thumbnail", { _tag: "centred", share: 0.6 }],
  ["logo", "card", { _tag: "centred", share: 0.4 }],
  ["logo", "hero", { _tag: "centred", share: 0.3 }],
];

describe("cover layout treatments", () => {
  it.each(treatments)("%s in a %s frame", (kind, frame, expected) => {
    expect(CoverLayout.layout(kind, 1.5, frame).treatment).toEqual(expected);
  });
});

describe("hero frame aspect", () => {
  it("is the well's 2:1 for a missing picture and for a logo", () => {
    expect(CoverLayout.layout(null, 1.2, "hero").frameAspect).toBe(2);
    expect(CoverLayout.layout("logo", 1, "hero").frameAspect).toBe(2);
  });

  it("follows a photo or card between 1:1 and 2:1", () => {
    expect(CoverLayout.layout("photo", 0.5, "hero").frameAspect).toBe(1);
    expect(CoverLayout.layout("photo", 1.5, "hero").frameAspect).toBe(1.5);
    expect(CoverLayout.layout("card", 2.9, "hero").frameAspect).toBe(2);
  });

  it("is free outside the hero", () => {
    expect(CoverLayout.layout("photo", 1.5, "card").frameAspect).toBeNull();
    expect(CoverLayout.layout("photo", 1.5, "thumbnail").frameAspect).toBeNull();
  });
});

describe("accepting a picture", () => {
  const cases: ReadonlyArray<readonly [number | null, number | null, boolean]> = [
    [null, null, true],
    [1200, 630, true],
    [200, 200, true],
    [199, 199, false],
    [1800, 600, true],
    [1801, 600, false],
    [200, 1000, false],
    [800, 0, false],
  ];
  it.each(cases)("%s × %s is %s", (width, height, expected) => {
    expect(CoverLayout.acceptsPicture(width, height)).toBe(expected);
  });
});

describe("corners", () => {
  it("are 22% of the side on a thumbnail, 18 on a card, 28 on a hero", () => {
    expect(CoverLayout.cornerRadius("thumbnail", 90)).toBeCloseTo(19.8);
    expect(CoverLayout.cornerRadius("card", 90)).toBe(18);
    expect(CoverLayout.cornerRadius("hero", 90)).toBe(28);
  });
});

describe("room for a card picture", () => {
  it("keeps at least the minimum margin", () => {
    expect(CoverLayout.room({ width: 100, height: 100 }, 0.06)).toEqual({ width: 80, height: 80 });
    expect(CoverLayout.room({ width: 400, height: 200 }, 0.06)).toEqual({
      width: 376,
      height: 176,
    });
    expect(CoverLayout.room({ width: 10, height: 10 }, 0.06)).toEqual({ width: 0, height: 0 });
  });
});

describe("GitHub avatars", () => {
  it("come from the owner of a repository link", () => {
    expect(CoverLayout.githubAvatar("https://github.com/example-owner/repo")).toBe(
      "https://github.com/example-owner.png?size=160",
    );
  });

  it("are not made for other hosts or a bare host", () => {
    expect(CoverLayout.githubAvatar("https://example.com/owner/repo")).toBeNull();
    expect(CoverLayout.githubAvatar("https://github.com/")).toBeNull();
    expect(CoverLayout.githubAvatar("not a url")).toBeNull();
  });
});
