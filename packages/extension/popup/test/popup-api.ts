import * as Effect from "effect/Effect";
import type * as HttpClientRequest from "effect/http/HttpClientRequest";

export const config = {
  apiBaseUrl: "https://seelater.example.com/api",
  deviceToken: "synthetic-token",
};

export interface StoredLink {
  readonly id: string;
  readonly url: string;
  readonly [field: string]: unknown;
}

export const link = (id: string, fields: Record<string, unknown> = {}): StoredLink => ({
  id,
  url: `https://example.com/${id}`,
  canonicalUrl: `https://example.com/${id}`,
  title: `Link ${id}`,
  status: "new",
  type: null,
  summary: null,
  language: null,
  imageUrl: null,
  author: null,
  tags: [],
  sourceDeviceId: "device-1",
  createdAt: "2026-01-01T00:00:00.000Z",
  enrichedAt: null,
  ...fields,
});

export interface Sent {
  readonly method: string;
  readonly path: string;
  readonly query: Record<string, string>;
}

export const make = (
  options: {
    readonly links?: ReadonlyArray<StoredLink>;
    readonly status?: number;
    readonly principal?: unknown;
    readonly digest?: unknown;
    readonly connect?: unknown;
    readonly topics?: Readonly<Record<string, string>>;
  } = {},
) => {
  const links = [...(options.links ?? [])];
  const sent: Array<Sent> = [];
  let beforeGet: (link: StoredLink) => StoredLink = (it) => it;
  const json = (body: unknown, status = 200) => Response.json(body, { status });
  const handler = (request: HttpClientRequest.HttpClientRequest) =>
    Effect.sync(() => {
      const url = new URL(request.url);
      const path = url.pathname.replace(/^\/api/, "");
      const query = Object.fromEntries(
        [...request.urlParams.params, ...url.searchParams].map(([name, value]) => [
          name,
          String(value),
        ]),
      );
      sent.push({ method: request.method, path, query });
      if (options.status !== undefined) {
        return json({ _tag: "Unauthorized", message: "synthetic" }, options.status);
      }
      if (path === "/auth/me") {
        return json(options.principal ?? { kind: "device", deviceId: "device-1" });
      }
      if (path === "/devices") {
        return json([
          {
            id: "device-0",
            name: "Old laptop",
            kind: "zen",
            mode: "control",
            createdAt: "2026-01-01T00:00:00.000Z",
          },
          {
            id: "device-1",
            name: "Zen on desk",
            kind: "zen",
            mode: "control",
            createdAt: "2026-01-01T00:00:00.000Z",
          },
        ]);
      }
      if (path === "/links" && request.method === "GET") {
        const wanted = query["url"];
        const ids = query["ids"]?.split(",");
        if (ids !== undefined) links.splice(0, links.length, ...links.map(beforeGet));
        const items = links
          .filter((it) => wanted === undefined || it.url === wanted)
          .filter((it) => ids === undefined || ids.includes(it.id));
        return json({ items: items.slice(0, Number(query["limit"] ?? 50)), nextCursor: null });
      }
      if (path === "/links" && request.method === "POST") {
        const body = JSON.parse(
          request.body._tag === "Uint8Array" ? new TextDecoder().decode(request.body.body) : "{}",
        ) as { url: string; title?: string };
        const existing = links.find((it) => it.url === body.url);
        if (existing !== undefined) return json({ ...existing, created: false }, 201);
        const created = link("saved", { url: body.url, title: body.title ?? null });
        links.unshift(created);
        return json({ ...created, created: true }, 201);
      }
      if (path === "/tabs/topics" && request.method === "POST") {
        const body = JSON.parse(
          request.body._tag === "Uint8Array" ? new TextDecoder().decode(request.body.body) : "{}",
        ) as { urls: ReadonlyArray<string> };
        return json({
          topics: body.urls.flatMap((url) =>
            options.topics?.[url] === undefined ? [] : [{ url, topic: options.topics[url] }],
          ),
        });
      }
      if (path === "/connect/info") return json(options.connect ?? { mcpUrl: null });
      if (path === "/digest/latest") {
        return options.digest === undefined
          ? json({ _tag: "NotFound", resource: "digest", id: "latest" }, 404)
          : json(options.digest);
      }
      if (path === "/search") {
        const needle = query["q"] ?? "";
        const hits = links
          .filter((it) => String(it["title"]).includes(needle))
          .map((it) => ({ link: it, score: 1 }));
        return json({ hits });
      }
      if (path === "/spaces") {
        return json({ spaces: [{ name: "Work", color: "blue", linkCount: 3 }] });
      }
      const id = path.replace(/^\/links\//, "");
      const index = links.findIndex((it) => it.id === id);
      if (index === -1) return json({ _tag: "NotFound", resource: "link", id }, 404);
      if (request.method === "DELETE") {
        links.splice(index, 1);
        return new Response(null, { status: 204 });
      }
      if (request.method === "PATCH") {
        const body = JSON.parse(
          request.body._tag === "Uint8Array" ? new TextDecoder().decode(request.body.body) : "{}",
        ) as Record<string, unknown>;
        links[index] = { ...links[index]!, ...body };
        return json(links[index]);
      }
      links[index] = beforeGet(links[index]!);
      return json(links[index]);
    });
  return {
    handler,
    sent,
    links,
    beforeGet: (next: (link: StoredLink) => StoredLink) => {
      beforeGet = next;
    },
  };
};
