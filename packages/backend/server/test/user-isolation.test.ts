import * as ApiTokenSecret from "@seelater/backend-auth/api-token-secret";
import * as SessionToken from "@seelater/backend-auth/session-token";
import * as Blobs from "@seelater/backend-platform/blobs";
import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Testing from "@seelater/backend-platform/testing";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as SecretHash from "@seelater/backend-users/secret-hash";
import * as Api from "@seelater/contracts-api/api";
import * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as HttpClient from "effect/http/HttpClient";
import * as HttpClientResponse from "effect/http/HttpClientResponse";
import * as HttpRouter from "effect/http/HttpRouter";
import * as Layer from "effect/Layer";
import * as ManagedRuntime from "effect/ManagedRuntime";
import * as Redacted from "effect/Redacted";
import { describe, expect, it } from "vitest";
import * as ApiLayer from "../src/api-layer.ts";

type User = Security.CurrentUser["Service"];

const world = (user: User) => {
  const mark = `zq${user.id.replaceAll("-", "")}`;
  return {
    user,
    mark,
    link: `${mark}-link`,
    device: `${mark}-device`,
    command: `${mark}-command`,
    token: `${mark}-token`,
    invite: `${mark}-invite`,
    inviteToken: `${mark}InviteToken`.padEnd(43, "x"),
    pairingCode: `${mark}PairingCode`.padEnd(43, "x"),
    bearer: `stash_${mark}-synthetic-secret`,
    session: `${mark}-synthetic-session`,
    passkey: `${mark}Passkey0000`,
    googleAccount: `google:${mark}-google`,
    sharedUrl: "https://example.com/shared-page",
  };
};
type World = ReturnType<typeof world>;

const seed = (w: World) =>
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    const hash = yield* ApiTokenSecret.hash(Redacted.make(w.bearer));
    const sessionId = yield* SessionToken.hash(Redacted.make(w.session));
    const u = w.user.id;
    yield* db.batch([
      D1Database.sql`INSERT INTO devices (id, user_id, name, kind, mode, tabs_taken_at)
        VALUES (${w.device}, ${u}, ${`${w.mark} Zen`}, 'zen', 'control',
          '2026-01-01T00:00:00.000Z')`,
      D1Database.sql`INSERT INTO api_tokens (id, user_id, device_id, hash)
        VALUES (${w.token}, ${u}, ${w.device}, ${hash})`,
      D1Database.sql`INSERT INTO sessions (id, user_id, method, expires_at)
        VALUES (${sessionId}, ${u}, 'passkey', '2999-01-01T00:00:00.000Z')`,
      D1Database.sql`INSERT INTO links (id, user_id, url, canonical_url, title, summary, text, type,
          source_device_id, enriched_at, vector_version, space, space_key, space_color)
        VALUES (${w.link}, ${u}, ${w.sharedUrl}, ${w.sharedUrl}, ${`Economics ${w.mark}`},
          ${`A summary about economics, ${w.mark}.`}, ${`Private text ${w.mark} economics`},
          'article', ${w.device}, '2026-01-01T00:01:00.000Z', 1, ${`Space ${w.mark}`},
          ${`space ${w.mark}`}, 'green')`,
      D1Database.sql`INSERT OR IGNORE INTO tags (name) VALUES (${`${w.mark}-tag`})`,
      D1Database.sql`INSERT INTO link_tags (link_id, tag_id, user_id)
        SELECT ${w.link}, id, ${u} FROM tags WHERE name = ${`${w.mark}-tag`}`,
      D1Database.sql`INSERT INTO open_tabs (user_id, device_id, url, title, last_seen_at)
        VALUES (${u}, ${w.device}, ${`https://example.com/${w.mark}-tab`}, ${`${w.mark} tab`},
          '2026-01-01T00:00:00.000Z')`,
      D1Database.sql`INSERT INTO commands (id, user_id, device_id, kind, payload)
        VALUES (${w.command}, ${u}, ${w.device}, 'close-tab',
          ${JSON.stringify({ kind: "close-tab", url: `https://example.com/${w.mark}-tab` })})`,
      D1Database.sql`INSERT INTO digests (user_id, period_start, period_end, generated_at, content)
        VALUES (${u}, '2026-01-05T00:00:00.000Z', '2026-01-12T00:00:00.000Z',
          '2026-01-12T06:00:00.000Z', ${JSON.stringify({
            periodStart: "2026-01-05T00:00:00.000Z",
            periodEnd: "2026-01-12T00:00:00.000Z",
            generatedAt: "2026-01-12T06:00:00.000Z",
            totals: { saved: 1, seen: 0, done: 0, archived: 0 },
            topTags: [{ name: `${w.mark}-tag`, count: 1 }],
            topTypes: [{ type: "article", count: 1 }],
            highlights: [
              { linkId: w.link, url: w.sharedUrl, title: `Economics ${w.mark}`, summary: null },
            ],
          })})`,
      D1Database.sql`INSERT INTO device_pairings (code_hash, user_id, device_id, expires_at)
        VALUES (${yield* SecretHash.hash(w.pairingCode)}, ${u}, ${w.device},
          '2999-01-01T00:00:00.000Z')`,
      D1Database.sql`INSERT INTO ai_usage (user_id, day, links) VALUES (${u}, '2026-01-01', 7)`,
      D1Database.sql`INSERT INTO passkeys (id, user_id, public_key, name)
        VALUES (${w.passkey}, ${u}, ${`${w.mark}PublicKey`}, ${`${w.mark} passkey`})`,
      D1Database.sql`INSERT INTO user_identities (provider, subject, user_id, label)
        VALUES ('google', ${`${w.mark}-google`}, ${u}, ${`${w.mark}@example.com`})`,
    ]);
    if (w.user.role === "owner") {
      yield* db.run(
        D1Database.sql`INSERT INTO invites (id, token_hash, created_by, expires_at)
          VALUES (${w.invite}, ${yield* SecretHash.hash(w.inviteToken)}, ${u},
            '2999-01-01T00:00:00.000Z')`,
      );
    }
    yield* Vectors.Vectors.use((vectors) =>
      vectors.upsert([
        {
          id: w.link,
          values: Testing.fakeEmbedding(`Economics ${w.mark}`),
          metadata: { [Vectors.userIdKey]: u },
        },
      ]),
    );
    yield* Blobs.Blobs.use((blobs) => blobs.put(Blobs.linkTextKey(w.link), `text ${w.mark}`));
  });

const snapshot = (w: World) =>
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    const tables = [
      "devices",
      "links",
      "link_tags",
      "open_tabs",
      "commands",
      "sessions",
      "device_pairings",
      "api_tokens",
      "digests",
      "user_identities",
      "ai_usage",
      "passkeys",
    ];
    const rows: Record<string, unknown> = {};
    for (const table of tables) {
      rows[table] = yield* db.all(
        D1Database.statement(`SELECT * FROM ${table} WHERE user_id = ? ORDER BY 1, 2`, w.user.id),
      );
    }
    rows["users"] = yield* db.all(D1Database.sql`SELECT * FROM users WHERE id = ${w.user.id}`);
    rows["invites"] = yield* db.all(
      D1Database.sql`SELECT * FROM invites WHERE created_by = ${w.user.id} ORDER BY id`,
    );
    rows["fts"] = yield* db.all(
      D1Database.sql`SELECT rowid, user_id FROM links_fts WHERE links_fts MATCH ${w.mark}`,
    );
    rows["vectors"] = yield* Vectors.Vectors.use((vectors) => vectors.getByIds([w.link]));
    rows["blob"] = yield* Blobs.Blobs.use((blobs) => blobs.getText(Blobs.linkTextKey(w.link)));
    rows["events"] = yield* Testing.TestLinkEvents.use((events) => events.publishedTo(w.user.id));
    rows["closed"] = (yield* Testing.TestLinkEvents.use((events) => events.closed)).includes(
      w.user.id,
    );
    return rows;
  });

const layerNoProvider = Layer.succeed(HttpClient.HttpClient)(
  HttpClient.make((request) =>
    Effect.succeed(HttpClientResponse.fromWeb(request, new Response("", { status: 404 }))),
  ),
);

const layerPlatform = Layer.mergeAll(
  Testing.layerDatabase,
  Testing.layerSeeLaterConfig({
    webOrigin: "https://web.example.com",
    mcpOrigin: "https://mcp.example.com",
  }),
  Testing.layerAi(),
  Testing.layerVectors,
  Testing.layerBlobs,
  Testing.layerGoogleConfig(),
  layerNoProvider,
  Testing.layerEnrichmentQueue,
  Testing.layerKv,
  Testing.layerLinkEvents,
);

const makeApp = async (attacker: World, victim: World) => {
  const platform = ManagedRuntime.make(layerPlatform);
  const context = await platform.context();
  await platform.runPromise(Effect.andThen(seed(attacker), seed(victim)));
  const app = HttpRouter.toWebHandler(
    ApiLayer.layer.pipe(Layer.provide(Layer.succeedContext(context))),
    { disableLogger: true },
  );
  return {
    handler: app.handler,
    snapshot: (w: World) => platform.runPromise(snapshot(w)),
    dispose: async () => {
      await app.dispose();
      await platform.dispose();
    },
  };
};

interface Input {
  readonly params?: Record<string, string>;
  readonly query?: Record<string, string>;
  readonly body?: unknown;
}

type Case =
  | {
      readonly kind: "resource";
      readonly input: (victim: World, attacker: World) => Input;
      readonly status: 404 | 403;
      readonly also?: ReadonlyArray<number>;
    }
  | {
      readonly kind: "own";
      readonly input?: (victim: World, attacker: World) => Input;
      readonly status: ReadonlyArray<number>;
    }
  | {
      readonly kind: "open";
      readonly input: (victim: World, attacker: World) => Input;
      readonly status: ReadonlyArray<number>;
      readonly changes?: ReadonlyArray<string>;
    };

const tabs = { takenAt: "2026-02-01T00:00:00.000Z", tabs: [] };

const cases: Record<string, Case> = {
  "links.save": {
    kind: "own",
    input: (victim) => ({
      body: { url: victim.sharedUrl, tags: [`${victim.mark}-tag`], space: { name: "Elsewhere" } },
    }),
    status: [200, 201],
  },
  "links.saveBatch": {
    kind: "own",
    input: (victim) => ({
      body: { links: [{ url: victim.sharedUrl }, { url: "https://example.com/another" }] },
    }),
    status: [201],
  },
  "links.list": {
    kind: "own",
    input: (victim) => ({
      query: { ids: victim.link, limit: "100", space: `Space ${victim.mark}` },
    }),
    status: [200],
  },
  "links.get": { kind: "resource", input: (v) => ({ params: { id: v.link } }), status: 404 },
  "links.update": {
    kind: "resource",
    input: (v) => ({ params: { id: v.link }, body: { status: "done", tags: ["taken"] } }),
    status: 404,
  },
  "links.spaces": { kind: "own", status: [200] },
  "links.remove": { kind: "resource", input: (v) => ({ params: { id: v.link } }), status: 404 },
  "search.search": {
    kind: "own",
    input: (victim) => ({ query: { q: `economics ${victim.mark}`, limit: "50" } }),
    status: [200],
  },

  "tabs.report": {
    kind: "resource",
    input: (v) => ({ params: { id: v.device }, body: tabs }),
    status: 404,
  },
  "tabs.list": { kind: "own", status: [200] },
  "tabs.topics": {
    kind: "own",
    input: (victim) => ({ body: { urls: [victim.sharedUrl] } }),
    status: [200],
  },
  "tabs.archive": {
    kind: "resource",
    input: (v) => ({
      body: { deviceId: v.device, url: `https://example.com/${v.mark}-tab` },
    }),
    status: 404,
  },
  "devices.list": { kind: "own", status: [200] },
  "devices.activity": { kind: "own", status: [200] },
  "devices.register": {
    kind: "own",
    input: () => ({ body: { name: "Attacker phone", kind: "ios" } }),
    status: [201],
  },
  "devices.update": {
    kind: "resource",
    input: (v) => ({ params: { id: v.device }, body: { mode: "view" } }),
    status: 404,
  },
  "devices.remove": {
    kind: "resource",
    input: (v) => ({ params: { id: v.device } }),
    status: 404,
    also: [403],
  },
  "devices.sendCommand": {
    kind: "resource",
    input: (v) => ({
      params: { id: v.device },
      body: { kind: "close-tab", url: `https://example.com/${v.mark}-tab` },
    }),
    status: 404,
    also: [403],
  },
  "devices.listCommands": {
    kind: "resource",
    input: (v) => ({ params: { id: v.device } }),
    status: 404,
  },
  "devices.ackCommand": {
    kind: "resource",
    input: (v) => ({ params: { id: v.command }, body: { status: "done" } }),
    status: 404,
  },

  "tokens.list": { kind: "own", status: [200] },
  "tokens.create": {
    kind: "resource",
    input: (v) => ({ body: { deviceId: v.device } }),
    status: 404,
    also: [403],
  },
  "tokens.revoke": {
    kind: "resource",
    input: (v) => ({ params: { id: v.token } }),
    status: 404,
    also: [403],
  },

  "auth.me": { kind: "own", status: [200] },
  "auth.logout": { kind: "own", status: [204] },

  "digest.latest": { kind: "own", status: [200] },

  "pairings.approve": {
    kind: "own",
    input: (_, attacker) => ({
      body: { code: `${attacker.mark}NewCode`.padEnd(43, "y"), name: "Attacker Zen" },
    }),
    status: [201],
  },
  "pairings.claim": {
    kind: "open",
    input: (_, attacker) => ({ body: { code: `${attacker.mark}Unknown`.padEnd(43, "y") } }),
    status: [404],
  },

  "connect.info": { kind: "own", status: [200] },
  "events.stream": { kind: "own", status: [426] },

  "members.me": { kind: "own", status: [200] },
  "members.list": { kind: "resource", input: () => ({}), status: 403 },
  "members.remove": {
    kind: "resource",
    input: (v) => ({ params: { id: v.user.id } }),
    status: 403,
  },
  "invites.list": { kind: "resource", input: () => ({}), status: 403 },
  "invites.create": { kind: "resource", input: () => ({}), status: 403 },
  "invites.revoke": {
    kind: "resource",
    input: (v) => ({ params: { id: v.invite } }),
    status: 403,
  },
  "invites.check": {
    kind: "open",
    input: (_, attacker) => ({ body: { token: `${attacker.mark}NotAnInvite`.padEnd(43, "y") } }),
    status: [404],
  },

  "signIn.providers": { kind: "open", input: () => ({}), status: [200] },
  "signIn.passkeyOptions": { kind: "open", input: () => ({}), status: [200] },
  "signIn.passkeySignIn": {
    kind: "open",
    input: (v) => ({
      body: {
        challengeId: "AAAAAAAAAAAAAAAAAAAAAAAA",
        credential: {
          id: v.passkey,
          rawId: v.passkey,
          type: "public-key",
          response: { clientDataJSON: "e30", authenticatorData: "AA", signature: "AA" },
          clientExtensionResults: {},
        },
      },
    }),
    status: [403],
  },
  "signIn.passkeySignUpOptions": {
    kind: "open",
    input: (_, attacker) => ({ body: { invite: `${attacker.mark}NotAnInvite`.padEnd(43, "y") } }),
    status: [404],
  },
  "signIn.passkeySignUp": {
    kind: "open",
    input: (v, attacker) => ({
      body: {
        challengeId: "AAAAAAAAAAAAAAAAAAAAAAAA",
        invite: `${attacker.mark}NotAnInvite`.padEnd(43, "y"),
        credential: {
          id: v.passkey,
          rawId: v.passkey,
          type: "public-key",
          response: { clientDataJSON: "e30", attestationObject: "AA" },
          clientExtensionResults: {},
        },
      },
    }),
    status: [403],
  },
  "signIn.googleStart": { kind: "open", input: () => ({}), status: [302] },
  "signIn.googleCallback": {
    kind: "open",
    input: (_, attacker) => ({ query: { code: "synthetic-code", state: `${attacker.mark}State` } }),
    status: [302],
  },
  "signIn.googleExchange": {
    kind: "open",
    input: (_, attacker) => ({
      body: {
        code: `${attacker.mark}Unknown`.padEnd(43, "y"),
        codeVerifier: "v".repeat(43),
        deviceName: "Attacker iPhone",
      },
    }),
    status: [404],
  },
  "signIn.methods": { kind: "own", status: [200, 403] },
  "signIn.passkeyAddOptions": { kind: "own", status: [200, 403] },
  "signIn.passkeyAdd": {
    kind: "own",
    input: (v) => ({
      body: {
        challengeId: "AAAAAAAAAAAAAAAAAAAAAAAA",
        credential: {
          id: v.passkey,
          rawId: v.passkey,
          type: "public-key",
          response: { clientDataJSON: "e30", attestationObject: "AA" },
          clientExtensionResults: {},
        },
      },
    }),
    status: [400, 403],
  },
  "signIn.passkeyRemove": {
    kind: "resource",
    input: (v) => ({ params: { id: v.passkey } }),
    status: 404,
    also: [403],
  },
  "signIn.googleLink": { kind: "own", input: () => ({ body: {} }), status: [200, 403] },
  "signIn.accountRemove": {
    kind: "resource",
    input: (v) => ({ params: { id: v.googleAccount } }),
    status: 404,
    also: [403],
  },
};

interface EndpointShape {
  readonly method: string;
  readonly path: string;
  readonly middlewares: ReadonlySet<unknown>;
}
const endpoints = Object.entries(
  Api.SeeLaterApi.groups as unknown as Record<
    string,
    { readonly endpoints: Record<string, EndpointShape> }
  >,
).flatMap(([group, { endpoints: byName }]) =>
  Object.entries(byName).map(([name, endpoint]) => ({
    key: `${group}.${name}`,
    method: endpoint.method,
    path: endpoint.path,
    guarded: endpoint.middlewares.has(Security.Authorization),
  })),
);

const build = (endpoint: (typeof endpoints)[number], input: Input, headers: HeadersInit) => {
  const params = { ...input.params };
  const path = endpoint.path.replaceAll(/:(\w+)/g, (_, name: string) => {
    const value = params[name];
    if (value === undefined) throw new Error(`${endpoint.key}: no value for :${name}`);
    delete params[name];
    return encodeURIComponent(value);
  });
  if (Object.keys(params).length > 0) {
    throw new Error(`${endpoint.key}: ${endpoint.path} has no :${Object.keys(params).join(", :")}`);
  }
  const query = new URLSearchParams(input.query).toString();
  return new Request(`http://localhost${path}${query === "" ? "" : `?${query}`}`, {
    method: endpoint.method,
    headers:
      input.body === undefined ? headers : { ...headers, "content-type": "application/json" },
    ...(input.body === undefined ? {} : { body: JSON.stringify(input.body) }),
  });
};

const traces = (victim: World) =>
  victim.user.role === "owner" ? [victim.mark] : [victim.mark, victim.user.id];

const sent = (input: Input): ReadonlyArray<string> => {
  const found: Array<string> = [];
  const walk = (value: unknown): void => {
    if (typeof value === "string") found.push(value);
    else if (value !== null && typeof value === "object") Object.values(value).forEach(walk);
  };
  walk([input.params, input.query, input.body]);
  return found.sort((a, b) => b.length - a.length);
};

const attacker = world(Testing.member);
const victims = [world(Testing.otherMember), world(Testing.owner)];

describe("isolation between users, for every endpoint of SeeLaterApi", () => {
  it("knows every endpoint, and nothing that is not one", () => {
    expect(endpoints.length).toBeGreaterThan(30);
    expect(Object.keys(cases).sort()).toEqual(endpoints.map((endpoint) => endpoint.key).sort());
  });

  it("treats an endpoint as open exactly when the definition leaves it unguarded", () => {
    for (const endpoint of endpoints) {
      expect(cases[endpoint.key]?.kind === "open", endpoint.key).toBe(!endpoint.guarded);
    }
  });

  it("calls every endpoint that takes an id with the victim's id", () => {
    for (const endpoint of endpoints) {
      const found = cases[endpoint.key];
      if (!endpoint.path.includes(":") || found === undefined) continue;
      expect(found.kind, endpoint.key).toBe("resource");
      const input = found.input?.(victims[0]!, attacker) ?? {};
      const values = Object.values(input.params ?? {});
      expect(values.length, endpoint.key).toBeGreaterThan(0);
      for (const value of values) {
        expect(
          value.includes(victims[0]!.mark) || value === victims[0]!.user.id,
          `${endpoint.key}: ${value}`,
        ).toBe(true);
      }
    }
  });

  describe.each(victims.map((victim) => [victim.user.role, victim] as const))(
    "a member against the %s",
    (_, victim) => {
      const credentials = {
        session: { cookie: `stash_session=${attacker.session}` },
        "device token": { authorization: `Bearer ${attacker.bearer}` },
      };

      it.each(endpoints.map((endpoint) => [endpoint.key, endpoint] as const))(
        "%s",
        async (key, endpoint) => {
          const found = cases[key];
          if (found === undefined) throw new Error(`${key} has no isolation case`);
          const input = found.input?.(victim, attacker) ?? {};
          const tries =
            found.kind === "open" ? { "no credential": {} } : (credentials as Record<string, {}>);

          for (const [credential, headers] of Object.entries(tries)) {
            const app = await makeApp(attacker, victim);
            try {
              const before = await app.snapshot(victim);
              const response = await app.handler(build(endpoint, input, headers));
              const text = await response.text();
              const label = `${key} with ${credential}: ${response.status} ${text.slice(0, 200)}`;

              const allowed =
                found.kind === "resource" ? [found.status, ...(found.also ?? [])] : found.status;
              expect(allowed, label).toContain(response.status);
              if (found.kind === "resource" && credential === "session") {
                expect(response.status, label).toBe(found.status);
              }
              const answered = sent(input).reduce(
                (rest, value) => rest.replaceAll(value, ""),
                text,
              );
              for (const trace of traces(victim)) expect(answered, label).not.toContain(trace);
              expect(await app.snapshot(victim), label).toEqual(before);
            } finally {
              await app.dispose();
            }
          }
        },
      );

      it("answers a missing id exactly as it answers the victim's", async () => {
        for (const endpoint of endpoints) {
          const found = cases[endpoint.key];
          if (found?.kind !== "resource" || found.status !== 404) continue;
          const ghost = world({ id: "user-ghost" as User["id"], role: "member" });
          const app = await makeApp(attacker, victim);
          try {
            const answers = [];
            for (const target of [victim, ghost]) {
              const response = await app.handler(
                build(endpoint, found.input(target, attacker), credentials.session),
              );
              const body = (await response.text()).replaceAll(target.mark, "<mark>");
              answers.push({ status: response.status, body });
            }
            expect(answers[0], endpoint.key).toEqual(answers[1]);
          } finally {
            await app.dispose();
          }
        }
      });
    },
  );

  it("the attacker's own calls do work: the checks above are not passing on errors", async () => {
    const app = await makeApp(attacker, victims[0]!);
    try {
      const headers = { cookie: `stash_session=${attacker.session}` };
      const get = async (path: string) =>
        (await app.handler(new Request(`http://localhost${path}`, { headers }))).text();
      expect(await get(`/links/${attacker.link}`)).toContain(attacker.mark);
      expect(await get("/links")).toContain(attacker.link);
      expect(await get(`/search?q=economics`)).toContain(attacker.link);
      expect(await get("/tabs")).toContain(`${attacker.mark}-tab`);
      expect(await get("/devices")).toContain(attacker.device);
      expect(await get(`/devices/${attacker.device}/commands`)).toContain(attacker.command);
      expect(await get("/tokens")).toContain(attacker.token);
      expect(await get("/digest/latest")).toContain(`${attacker.mark}-tag`);
    } finally {
      await app.dispose();
    }
  });
});
