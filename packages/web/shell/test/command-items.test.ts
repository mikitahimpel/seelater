import * as Link from "@seelater/contracts-domain/link";
import * as Schema from "effect/Schema";
import { describe, expect, it } from "vitest";
import * as CommandItems from "../src/command-items.ts";

const decodeLink = Schema.decodeUnknownSync(Link.Link);
const link = (id: string) =>
  decodeLink({
    id,
    url: `https://example.com/${id}`,
    canonicalUrl: null,
    title: `Article ${id}`,
    status: "new",
    type: null,
    summary: null,
    language: null,
    imageUrl: null,
    author: null,
    tags: [],
    sourceDeviceId: null,
    createdAt: "2026-01-01T00:00:00.000Z",
    enrichedAt: null,
  });

const base: CommandItems.Input = {
  text: "",
  savable: undefined,
  links: [],
  recents: [],
  connector: true,
};

const kinds = (items: ReadonlyArray<CommandItems.Item>) => items.map((item) => item.kind);

describe("command items", () => {
  it("offers the actions and the recent searches for an empty bar", () => {
    const items = CommandItems.build({ ...base, recents: ["rust", "economics"] });
    expect(kinds(items)).toEqual(["action", "action", "action", "action", "recent", "recent"]);
  });

  it("leaves the connector action out when there is no connector", () => {
    const items = CommandItems.build({ ...base, connector: false });
    expect(items.map((item) => (item.kind === "action" ? item.action.id : ""))).toEqual([
      "inbox",
      "open-now",
      "settings",
    ]);
  });

  it("offers a search and the found links for typed words, and the matching actions", () => {
    const items = CommandItems.build({
      ...base,
      text: "settings",
      links: ["a", "b"].map(link),
    });
    expect(kinds(items)).toEqual(["search", "link", "link", "action"]);
  });

  it("caps the links", () => {
    const items = CommandItems.build({
      ...base,
      text: "xyz",
      links: ["a", "b", "c", "d", "e", "f", "g"].map(link),
    });
    expect(items.filter((item) => item.kind === "link")).toHaveLength(CommandItems.maxLinks);
  });

  it("offers to save a typed URL first, in place of the plain search", () => {
    const url = Link.Url.make("https://example.com/new");
    const items = CommandItems.build({
      ...base,
      text: "example.com/new",
      savable: { url, label: "example.com/new" },
      links: [link("a")],
    });
    expect(kinds(items)).toEqual(["save", "link"]);
  });

  it("matches actions by every word, in any order", () => {
    const items = CommandItems.build({ ...base, text: "address copy" });
    expect(items.flatMap((item) => (item.kind === "action" ? [item.action.id] : []))).toEqual([
      "copy-connector",
    ]);
  });

  it("names the sections", () => {
    expect(CommandItems.sectionOf({ kind: "search", query: "x" })).toBe("Search");
    expect(CommandItems.sectionOf({ kind: "link", link: link("a") })).toBe("Saved links");
  });

  it("steps round, starting from either end", () => {
    expect(CommandItems.step(-1, 3, 1)).toBe(0);
    expect(CommandItems.step(-1, 3, -1)).toBe(2);
    expect(CommandItems.step(2, 3, 1)).toBe(0);
    expect(CommandItems.step(0, 3, -1)).toBe(2);
    expect(CommandItems.step(0, 0, 1)).toBe(-1);
  });

  it("searches only from two characters", () => {
    expect(CommandItems.searchable("a")).toBe(false);
    expect(CommandItems.searchable(" ab ")).toBe(true);
  });
});
