import { describe, expect, it } from "vitest";
import * as SearchIntent from "../src/search-intent.ts";
import * as Translator from "@seelater/web-i18n/translator";

const known: SearchIntent.Known = {
  devices: [
    { id: "d-mac", name: "Work Mac" },
    { id: "d-phone", name: "iPhone" },
  ],
  spaces: ["Research", "Reading list"],
  tags: ["economics", "rust"],
};

describe("search intent", () => {
  it("leaves a plain phrase as it is", () => {
    expect(SearchIntent.parse("interest rates", known)).toEqual({
      ...SearchIntent.empty,
      q: "interest rates",
    });
  });

  it.each([
    ["rust last week", "week"],
    ["rust from the past month", "month"],
    ["rust in the last year", "year"],
    ["this week rust", "week"],
  ])("reads the period in %s", (text, range) => {
    const intent = SearchIntent.parse(text, known);
    expect(intent.range).toBe(range);
    expect(intent.q).toBe("rust");
  });

  it("reads a device named after on, or by its own name", () => {
    expect(SearchIntent.parse("rust on the Mac", known)).toMatchObject({
      device: "d-mac",
      q: "rust",
    });
    expect(SearchIntent.parse("articles from my iphone", known)).toMatchObject({
      device: "d-phone",
      q: "articles",
    });
    expect(SearchIntent.parse("iphone rust", known)).toMatchObject({
      device: "d-phone",
      q: "rust",
    });
  });

  it("does not take a short word for a device", () => {
    expect(
      SearchIntent.parse("pc games", { ...known, devices: [{ id: "x", name: "PC" }] }),
    ).toMatchObject({ device: "", q: "pc games" });
  });

  it("reads status words", () => {
    expect(SearchIntent.parse("unread rust", known)).toMatchObject({ status: "new", q: "rust" });
    expect(SearchIntent.parse("rust done", known)).toMatchObject({ status: "done", q: "rust" });
    expect(SearchIntent.parse("seen rust", known)).toMatchObject({ status: "seen", q: "rust" });
    expect(SearchIntent.parse("new york", known)).toMatchObject({ status: "", q: "new york" });
  });

  it("reads a known space and a #tag", () => {
    expect(SearchIntent.parse("rust in Research", known)).toMatchObject({
      space: "Research",
      q: "rust",
    });
    expect(SearchIntent.parse("#economics housing", known)).toMatchObject({
      tag: "economics",
      q: "housing",
    });
    expect(SearchIntent.parse("economics housing", known).tag).toBe("");
  });

  it("reads several at once and keeps the rest in order", () => {
    const intent = SearchIntent.parse("unread housing links on the Mac last week", known);
    expect(intent).toEqual({
      q: "housing links",
      status: "new",
      device: "d-mac",
      range: "week",
      space: "",
      tag: "",
    });
  });

  it("lists chips in a fixed order with their names", () => {
    const intent = SearchIntent.parse("rust last week on the Mac unread", known);
    expect(SearchIntent.chips(intent, known, Translator.english)).toEqual([
      { kind: "status", label: "New" },
      { kind: "device", label: "Work Mac" },
      { kind: "range", label: "Past week" },
    ]);
    expect(SearchIntent.isEmpty(SearchIntent.parse("rust", known))).toBe(true);
    expect(SearchIntent.isEmpty(intent)).toBe(false);
  });
});
