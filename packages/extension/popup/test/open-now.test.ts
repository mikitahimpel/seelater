import { describe, expect, it } from "@effect/vitest";
import * as Testing from "@seelater/ext-platform/testing";
import * as Effect from "effect/Effect";
import * as OpenNow from "../src/open-now.ts";
import * as PopupApi from "./popup-api.ts";

const on = (id: number, host: string, fields: Partial<Parameters<typeof Testing.tab>[0]> = {}) =>
  Testing.tab({ id, url: `https://${host}/p/${id}`, title: `Page ${id}`, ...fields });

const tabs = [
  on(1, "docs.example.org"),
  on(2, "www.example.org"),
  on(3, "blog.example.co.uk"),
  on(4, "example.co.uk"),
  on(5, "example.net"),
  on(6, "example.com", { pinned: true }),
  on(7, "private.example.io", { incognito: true }),
  Testing.tab({ id: 8, url: "about:config", title: null }),
  on(9, "news.example.org"),
];

describe("open now", () => {
  it("finds the registrable domain", () => {
    expect(OpenNow.registrableDomain("docs.example.org")).toBe("example.org");
    expect(OpenNow.registrableDomain("blog.example.co.uk")).toBe("example.co.uk");
    expect(OpenNow.registrableDomain("example.com")).toBe("example.com");
  });

  it.effect("groups by domain, the biggest first, with single-tab sites under Other", () =>
    Effect.gen(function* () {
      const groups = yield* OpenNow.load();
      expect(groups.map((group) => [group.label, group.tabs.map((tab) => tab.id)])).toEqual([
        ["example.org", [1, 2, 9]],
        ["example.co.uk", [3, 4]],
        ["Other", [5]],
      ]);
    }).pipe(Effect.provide(Testing.make({ tabs }))),
  );

  it.effect("groups by the server's topic first, and falls back to the domain", () => {
    const topics = {
      "https://docs.example.org/p/1": "Effect",
      "https://example.net/p/5": "Effect",
      "https://example.co.uk/p/4": "Travel",
    };
    const api = PopupApi.make({ topics });
    return Effect.gen(function* () {
      const groups = yield* OpenNow.load();
      expect(groups.map((group) => [group.label, group.tabs.map((tab) => tab.id)])).toEqual([
        ["Effect", [1, 5]],
        ["example.org", [2, 9]],
        ["Other", [3, 4]],
      ]);
    }).pipe(Effect.provide(Testing.make({ tabs, config: PopupApi.config, handler: api.handler })));
  });

  it.effect("asks for each URL's topic only until it is known", () => {
    const api = PopupApi.make({ topics: { "https://example.net/p/5": "Net" } });
    const known = new Map<string, string>();
    return Effect.gen(function* () {
      yield* OpenNow.load(known);
      expect(known.get("https://example.net/p/5")).toBe("Net");
      yield* OpenNow.load(known);
      const asked = api.sent.filter((it) => it.path === "/tabs/topics");
      expect(asked.length).toBe(2);
    }).pipe(Effect.provide(Testing.make({ tabs, config: PopupApi.config, handler: api.handler })));
  });

  it.effect("closes only the tabs it is given", () =>
    Effect.gen(function* () {
      yield* OpenNow.closeGroup([1, 2]);
      const open = (yield* (yield* Testing.TestTabs).all).map((tab) => tab.id);
      expect(open).toEqual([3, 4, 5, 6, 7, 8, 9]);
    }).pipe(Effect.provide(Testing.make({ tabs }))),
  );

  it.effect("saves a group and closes the tabs that were saved", () => {
    const api = PopupApi.make();
    return Effect.gen(function* () {
      const saved = yield* OpenNow.saveGroup([3, 4]);
      expect(saved.urls).toHaveLength(2);
      const open = (yield* (yield* Testing.TestTabs).all).map((tab) => tab.id);
      expect(open).not.toContain(3);
      expect(open).not.toContain(4);
      expect(open).toContain(1);
    }).pipe(Effect.provide(Testing.make({ tabs, config: PopupApi.config, handler: api.handler })));
  });

  it.effect("keeps the tabs open when the save fails", () =>
    Effect.gen(function* () {
      const saved = yield* OpenNow.saveGroup([3, 4]);
      expect(saved.problem).toBe("NeedsSetup");
      expect(yield* (yield* Testing.TestTabs).all).toHaveLength(tabs.length);
    }).pipe(Effect.provide(Testing.make({ tabs }))),
  );
});
