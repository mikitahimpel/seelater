import { DOMWrapper, enableAutoUnmount } from "@vue/test-utils";
import * as ApiTesting from "@seelater/web-api-client/testing";
import * as Effect from "effect/Effect";
import { afterEach, describe, expect, it } from "vitest";
import * as Fixtures from "./fixtures.ts";
import { mountAt, settle } from "./mount-page.ts";

enableAutoUnmount(afterEach);

const digest = {
  periodStart: "2026-01-01T00:00:00.000Z",
  periodEnd: "2026-01-08T00:00:00.000Z",
  generatedAt: "2026-01-08T00:00:00.000Z",
  totals: { saved: 5, seen: 2, done: 0 },
  topTags: [],
  topTypes: [],
  highlights: ["a", "b", "c", "d"].map((id) => ({
    linkId: id,
    url: `https://www.example.com/articles/${id}`,
    title: `Example article ${id}`,
    summary: null,
  })),
};

const profile = {
  id: "user-1",
  displayName: "Dana Example",
  role: "owner",
  createdAt: "2026-01-01T00:00:00.000Z",
  dailyAiQuota: null,
  ai: { dailyQuota: null, usedToday: 0, waiting: 0, resetsAt: "2026-01-03T00:00:00.000Z" },
};

const routes = (
  overrides: ApiTesting.Routes = {},
  seen: ReadonlyArray<string> = ["b"],
): ApiTesting.Routes => ({
  "GET /digest/latest": () => ApiTesting.json(digest),
  "GET /links": () =>
    Fixtures.page(
      ["a", "b", "c"].map((id) =>
        Fixtures.link(id, { status: seen.includes(id) ? "seen" : "new" }),
      ),
    ),
  "GET /members/me": () => ApiTesting.json(profile),
  "GET /devices": () => ApiTesting.json([]),
  "GET /connect/info": () => ApiTesting.json({ mcpUrl: "https://mcp.example.com/mcp" }),
  "PATCH /links/:id": (_, { id = "" }) => ApiTesting.json(Fixtures.link(id, { status: "done" })),
  ...overrides,
});

const body = (wrapper: { element: Element }) => new DOMWrapper(wrapper.element.ownerDocument.body);

describe("today page", () => {
  it("greets the member and shows up to three picks with how many are read", async () => {
    const { wrapper } = await mountAt("/today", routes());
    await settle();

    expect(wrapper.find("[data-slot=page-header-title]").text()).toMatch(
      /^Good (morning|afternoon|evening), Dana$/,
    );
    expect(wrapper.find("[data-slot=page-header-subtitle]").text()).toBe("1 of 3 read");
    const rows = wrapper.findAll("[data-slot=today-picks] [data-slot=link-row]");
    expect(rows).toHaveLength(3);
  });

  it("marks the selected pick done with E, and says how many are read", async () => {
    const bodies: Array<unknown> = [];
    let status = "new";
    const { wrapper, press } = await mountAt(
      "/today",
      routes({
        "GET /links": () =>
          Fixtures.page([
            Fixtures.link("a", { status }),
            Fixtures.link("b", { status: "seen" }),
            Fixtures.link("c", { status: "seen" }),
          ]),
        "PATCH /links/:id": (request) =>
          Fixtures.body(request).pipe(
            Effect.map((payload) => {
              bodies.push(payload);
              status = "done";
              return ApiTesting.json(Fixtures.link("a", { status: "done" }));
            }),
          ),
      }),
    );
    await settle();
    expect(wrapper.find("[data-slot=page-header-subtitle]").text()).toBe("2 of 3 read");

    await press("ArrowDown");
    await press("e");
    await settle();

    expect(bodies).toEqual([{ status: "done" }]);
    expect(wrapper.find("[data-slot=page-header-subtitle]").text()).toBe("3 of 3 read");
    expect(wrapper.find("[data-slot=today-finished]").exists()).toBe(true);
  });

  it("says what fills it when there is no digest yet", async () => {
    const { wrapper } = await mountAt(
      "/today",
      routes({
        "GET /digest/latest": () =>
          ApiTesting.json({ _tag: "NotFound", resource: "digest", id: "latest" }, 404),
      }),
    );
    await settle();

    const empty = wrapper.find("[data-slot=today-empty]");
    expect(empty.text()).toContain("No picks yet");
    expect(empty.text()).toContain("up to three links");
    expect(wrapper.find("[data-slot=page-header-subtitle]").text()).toBe("");
  });

  it("offers the Claude card once, and keeps it away after Not now", async () => {
    const { wrapper } = await mountAt("/today", routes());
    await settle();
    expect(wrapper.find("[data-slot=claude-card]").exists()).toBe(true);
    expect(wrapper.find("[data-slot=claude-card] input").element).toHaveProperty(
      "value",
      "https://mcp.example.com/mcp",
    );

    await wrapper.find("[data-action=dismiss-claude-card]").trigger("click");
    await settle();
    expect(wrapper.find("[data-slot=claude-card]").exists()).toBe(false);
    expect(body(wrapper).find("[data-slot=claude-card]").exists()).toBe(false);
  });

  it("leaves the Claude card out when the deploy has no connector", async () => {
    const { wrapper } = await mountAt(
      "/today",
      routes({ "GET /connect/info": () => ApiTesting.json({ mcpUrl: null }) }),
    );
    await settle();
    expect(wrapper.find("[data-slot=claude-card]").exists()).toBe(false);
  });
});
