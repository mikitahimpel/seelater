import * as Security from "@seelater/contracts-api/security";
import * as User from "@seelater/contracts-domain/user";
import * as Clock from "effect/Clock";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Queue from "effect/Queue";
import * as Redacted from "effect/Redacted";
import * as Schema from "effect/Schema";
import * as Ai from "./ai.ts";
import * as AnthropicConfig from "./anthropic-config.ts";
import * as Blobs from "./blobs.ts";
import * as D1Database from "./d1-database.ts";
import * as EnrichmentQueue from "./enrichment-queue.ts";
import * as GoogleConfig from "./google-config.ts";
import * as Kv from "./kv.ts";
import * as LinkEvents from "./link-events.ts";
import type * as Live from "./live.ts";
import * as SqliteD1 from "./sqlite-d1.ts";
import * as SeeLaterConfig from "./seelater-config.ts";
import * as TestingSchema from "./testing-schema.ts";
import * as Vectors from "./vectors.ts";

export const layerD1Database: Layer.Layer<D1Database.Database> = Layer.effect(D1Database.Database)(
  Effect.map(
    Effect.acquireRelease(Effect.sync(SqliteD1.make), (d1) => Effect.sync(() => d1.close())),
    D1Database.make,
  ),
);

export const owner: Security.CurrentUser["Service"] = {
  id: User.UserId.make("owner"),
  role: "owner",
};

export const member: Security.CurrentUser["Service"] = {
  id: User.UserId.make("user-member"),
  role: "member",
};

export const otherMember: Security.CurrentUser["Service"] = {
  id: User.UserId.make("user-other"),
  role: "member",
};

export const layerDatabase: Layer.Layer<D1Database.Database> = Layer.effectDiscard(
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    yield* db.exec(TestingSchema.schema);
    yield* db.batch([
      D1Database.sql`INSERT INTO users (id, display_name, role, daily_ai_quota)
        VALUES (${owner.id}, ${"Owner"}, ${"owner"}, ${null})`,
      D1Database.sql`INSERT INTO users (id, display_name, role, daily_ai_quota)
        VALUES (${member.id}, ${"Member"}, ${"member"}, ${User.defaultMemberDailyAiQuota})`,
      D1Database.sql`INSERT INTO users (id, display_name, role, daily_ai_quota)
        VALUES (${otherMember.id}, ${"Other member"}, ${"member"}, ${User.defaultMemberDailyAiQuota})`,
    ]);
  }).pipe(Effect.orDie),
).pipe(Layer.provideMerge(layerD1Database));

export const layerCurrentUser = (
  user: Security.CurrentUser["Service"] = owner,
): Layer.Layer<Security.CurrentUser> => Layer.succeed(Security.CurrentUser)(user);

export const as =
  (user: Security.CurrentUser["Service"]) =>
  <A, E, R>(
    effect: Effect.Effect<A, E, R>,
  ): Effect.Effect<A, E, Exclude<R, Security.CurrentUser>> =>
    Effect.provideService(effect, Security.CurrentUser, user);

export class TestEnrichmentQueue extends Context.Service<
  TestEnrichmentQueue,
  {
    readonly receive: Effect.Effect<EnrichmentQueue.EnrichmentMessage>;
    readonly drain: Effect.Effect<ReadonlyArray<EnrichmentQueue.EnrichmentMessage>>;
  }
>()("@seelater/backend-platform/TestEnrichmentQueue") {}

export const layerEnrichmentQueue: Layer.Layer<
  EnrichmentQueue.EnrichmentQueue | TestEnrichmentQueue
> = Layer.effectContext(
  Effect.gen(function* () {
    const queue = yield* Queue.unbounded<typeof EnrichmentQueue.EnrichmentMessage.Encoded>();
    const decode = Schema.decodeSync(EnrichmentQueue.EnrichmentMessage);
    const binding: EnrichmentQueue.QueueBinding = {
      send: async (message) => Queue.offerUnsafe(queue, structuredClone(message)),
      sendBatch: async (messages) => {
        for (const { body } of messages) Queue.offerUnsafe(queue, structuredClone(body));
      },
    };
    return Context.make(EnrichmentQueue.EnrichmentQueue, EnrichmentQueue.make(binding)).pipe(
      Context.add(TestEnrichmentQueue, {
        receive: Effect.map(Queue.take(queue), decode),
        drain: Effect.map(Queue.clear(queue), (messages) =>
          messages.map((message) => decode(message)),
        ),
      }),
    );
  }),
);

const cosine = (a: ReadonlyArray<number>, b: ReadonlyArray<number>): number => {
  let dot = 0;
  let normA = 0;
  let normB = 0;
  for (let i = 0; i < a.length; i++) {
    const x = a[i] ?? 0;
    const y = b[i] ?? 0;
    dot += x * y;
    normA += x * x;
    normB += y * y;
  }
  return normA === 0 || normB === 0 ? 0 : dot / Math.sqrt(normA * normB);
};

const matchesFilter = (metadata: Vectors.Metadata, filter: Vectors.Metadata | undefined) =>
  filter === undefined || Object.entries(filter).every(([key, value]) => metadata[key] === value);

export const layerVectors: Layer.Layer<Vectors.Vectors> = Layer.sync(Vectors.Vectors)(() => {
  const store = new Map<string, { values: Array<number>; metadata: Vectors.Metadata }>();
  const dimensions = () => store.values().next().value?.values.length;
  const checkDimensions = (length: number) => {
    const expected = dimensions();
    if (expected !== undefined && expected !== length) {
      throw new RangeError(`expected ${expected} dimensions, got ${length}`);
    }
  };
  return Vectors.make({
    upsert: async (vectors) => {
      for (const vector of vectors) checkDimensions(vector.values.length);
      for (const { id, values, metadata } of vectors)
        store.set(id, { values, metadata: metadata ?? {} });
    },
    query: async (vector, { topK, filter }) => {
      checkDimensions(vector.length);
      const matches = [...store.entries()]
        .filter(([, entry]) => matchesFilter(entry.metadata, filter))
        .map(([id, entry]) => ({
          id,
          score: cosine(vector, entry.values),
          metadata: entry.metadata,
        }))
        .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id))
        .slice(0, topK);
      return { matches };
    },
    getByIds: async (ids) =>
      ids.flatMap((id) => {
        const entry = store.get(id);
        return entry === undefined ? [] : [{ id, values: entry.values, metadata: entry.metadata }];
      }),
    deleteByIds: async (ids) => {
      for (const id of ids) store.delete(id);
    },
  });
});

export const layerBlobs: Layer.Layer<Blobs.Blobs> = Layer.sync(Blobs.Blobs)(() => {
  const store = new Map<string, Blobs.Blob>();
  const encoder = new TextEncoder();
  return Blobs.withText({
    put: (key, body, options = {}) =>
      Effect.sync(() => {
        store.set(key, {
          bytes: typeof body === "string" ? encoder.encode(body) : body.slice(),
          contentType: Option.fromNullishOr(options.contentType),
        });
      }),
    get: (key) => Effect.sync(() => Option.fromNullishOr(store.get(key))),
    delete: (key) => Effect.sync(() => void store.delete(key)),
    deleteMany: (keys) =>
      Effect.sync(() => {
        for (const key of keys) store.delete(key);
      }),
  });
});

export const layerKv: Layer.Layer<Kv.Kv> = Layer.sync(Kv.Kv)(() => {
  const store = new Map<string, { value: string; expiresAt: number }>();
  return {
    get: (key) =>
      Effect.map(Clock.currentTimeMillis, (now) => {
        const entry = store.get(key);
        if (entry === undefined) return Option.none();
        if (entry.expiresAt <= now) {
          store.delete(key);
          return Option.none();
        }
        return Option.some(entry.value);
      }),
    put: (key, value, options = {}) =>
      Effect.map(Clock.currentTimeMillis, (now) => {
        const ttl = options.expirationTtl;
        store.set(key, { value, expiresAt: ttl === undefined ? Infinity : now + ttl * 1000 });
      }),
    delete: (key) => Effect.sync(() => void store.delete(key)),
  };
});

const fnv1a = (text: string): number => {
  let hash = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193);
  }
  return hash >>> 0;
};

export const fakeEmbedding = (
  text: string,
  dimensions: number = Ai.embeddingDimensions,
): Ai.Embedding => {
  const vector = Array.from({ length: dimensions }, () => 0);
  const words = text.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? [];
  for (const word of words) {
    const index = fnv1a(word) % dimensions;
    vector[index] = (vector[index] ?? 0) + 1;
  }
  const norm = Math.sqrt(vector.reduce((sum, x) => sum + x * x, 0));
  return norm === 0 ? vector.map((_, i) => (i === 0 ? 1 : 0)) : vector.map((x) => x / norm);
};

export const layerAi = (options: { readonly dimensions?: number } = {}): Layer.Layer<Ai.Ai> =>
  Layer.succeed(Ai.Ai)({
    embed: (texts) => Effect.succeed(texts.map((text) => fakeEmbedding(text, options.dimensions))),
  });

export const layerSeeLaterConfig = (
  overrides: Partial<SeeLaterConfig.SeeLaterConfig["Service"]> = {},
): Layer.Layer<SeeLaterConfig.SeeLaterConfig> =>
  Layer.succeed(SeeLaterConfig.SeeLaterConfig)({
    webOrigin: "https://example.com",
    archiveAfterDays: SeeLaterConfig.defaultArchiveAfterDays,
    ...overrides,
  });

export const layerGoogleConfig = (
  endpoints: GoogleConfig.Endpoints = GoogleConfig.fakeEndpoints("https://idp.example.com"),
): Layer.Layer<GoogleConfig.GoogleConfig> =>
  Layer.succeed(GoogleConfig.GoogleConfig)({
    configured: true,
    clientId: "synthetic-google-client-id",
    clientSecret: Redacted.make("synthetic-google-client-secret"),
    endpoints,
  });

export const layerGoogleNotConfigured: Layer.Layer<GoogleConfig.GoogleConfig> = Layer.succeed(
  GoogleConfig.GoogleConfig,
)({ configured: false });

export const layerAnthropicConfig: Layer.Layer<AnthropicConfig.AnthropicConfig> = Layer.succeed(
  AnthropicConfig.AnthropicConfig,
)({ apiKey: Redacted.make("synthetic-anthropic-key") });

export class TestLinkEvents extends Context.Service<
  TestLinkEvents,
  {
    readonly published: Effect.Effect<ReadonlyArray<LinkEvents.Published>>;
    readonly publishedTo: (userId: string) => Effect.Effect<ReadonlyArray<LinkEvents.Published>>;
    readonly closed: Effect.Effect<ReadonlyArray<string>>;
  }
>()("@seelater/backend-platform/TestLinkEvents") {}

export const layerLinkEvents: Layer.Layer<LinkEvents.LinkEvents | TestLinkEvents> =
  Layer.effectContext(
    Effect.sync(() => {
      const events: Array<{ userId: string; event: LinkEvents.Published }> = [];
      const closed: Array<string> = [];
      return Context.make(LinkEvents.LinkEvents, {
        publish: (userId, event) => Effect.sync(() => void events.push({ userId, event })),
        publishAll: (userId, all) =>
          Effect.sync(() => void events.push(...all.map((event) => ({ userId, event })))),
        close: (userId) => Effect.sync(() => void closed.push(userId)),
      }).pipe(
        Context.add(TestLinkEvents, {
          published: Effect.sync(() => events.map(({ event }) => event)),
          publishedTo: (userId) =>
            Effect.sync(() =>
              events.filter((entry) => entry.userId === userId).map(({ event }) => event),
            ),
          closed: Effect.sync(() => [...closed]),
        }),
      );
    }),
  );

export const layer: Layer.Layer<Live.Services | TestEnrichmentQueue | TestLinkEvents> =
  Layer.mergeAll(
    layerLinkEvents,
    layerD1Database,
    layerEnrichmentQueue,
    layerVectors,
    layerBlobs,
    layerKv,
    layerAi(),
    layerSeeLaterConfig(),
  );
