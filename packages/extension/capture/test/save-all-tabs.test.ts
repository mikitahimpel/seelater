import { describe, expect, it } from "@effect/vitest";
import * as Testing from "@seelater/ext-platform/testing";
import * as Effect from "effect/Effect";
import type * as HttpClientRequest from "effect/http/HttpClientRequest";
import * as SaveAllTabs from "../src/save-all-tabs.ts";

const config = { apiBaseUrl: "https://api.example.com", deviceToken: "synthetic-token" };

const stored = (url: string, created: boolean) => ({
  id: `link-${url.split("/").pop()}`,
  url,
  canonicalUrl: null,
  title: null,
  status: "new",
  type: null,
  summary: null,
  language: null,
  tags: [],
  sourceDeviceId: "device-1",
  createdAt: "2026-01-01T00:00:00.000Z",
  imageUrl: null,
  author: null,
  enrichedAt: null,
  created,
});

const api = (known: ReadonlyArray<string>) => {
  const removed: Array<string> = [];
  const handler = (request: HttpClientRequest.HttpClientRequest) =>
    Effect.sync(() => {
      if (request.method === "DELETE") {
        removed.push(new URL(request.url).pathname.split("/").pop() ?? "");
        return new Response(null, { status: 204 });
      }
      const body = JSON.parse(
        request.body._tag === "Uint8Array" ? new TextDecoder().decode(request.body.body) : "{}",
      ) as { url: string };
      return Response.json(stored(body.url, !known.includes(body.url)), { status: 201 });
    });
  return { removed, handler };
};

const page = (id: number, fields: Partial<Parameters<typeof Testing.tab>[0]> = {}) =>
  Testing.tab({ id, url: `https://example.com/page/${id}`, title: `Page ${id}`, ...fields });

const tabs = [
  page(1, { pinned: true }),
  page(2, { active: true }),
  Testing.tab({ id: 3, url: "about:config", title: null }),
  page(4),
  page(5, { url: "https://example.com/page/4" }),
];

describe("save all tabs", () => {
  it.effect("counts the savable tabs of the window, once per URL", () =>
    Effect.gen(function* () {
      expect(yield* SaveAllTabs.count).toBe(2);
    }).pipe(Effect.provide(Testing.make({ tabs }))),
  );

  it.effect("saves them without closing any, and reports only the links it created", () => {
    const { handler } = api(["https://example.com/page/4"]);
    return Effect.gen(function* () {
      const saved = yield* SaveAllTabs.saveAll;
      expect(saved.total).toBe(2);
      expect(saved.created).toEqual(["link-2"]);
      expect(saved.problem).toBeNull();
      const open = yield* (yield* Testing.TestTabs).all;
      expect(open).toHaveLength(tabs.length);
    }).pipe(Effect.provide(Testing.make({ tabs, config, handler })));
  });

  it.effect("undo deletes exactly the ids it is given", () => {
    const { handler, removed } = api([]);
    return Effect.gen(function* () {
      const ok = yield* SaveAllTabs.undo(["link-2" as never]);
      expect(ok).toBe(true);
      expect(removed).toEqual(["link-2"]);
    }).pipe(Effect.provide(Testing.make({ tabs, config, handler })));
  });

  it.effect("reports a problem when the api rejects the saves", () =>
    Effect.gen(function* () {
      const saved = yield* SaveAllTabs.saveAll;
      expect(saved.created).toEqual([]);
      expect(saved.problem).toBe("NeedsSetup");
    }).pipe(Effect.provide(Testing.make({ tabs }))),
  );
});
