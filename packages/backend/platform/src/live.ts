import * as Layer from "effect/Layer";
import * as Ai from "./ai.ts";
import * as Blobs from "./blobs.ts";
import * as D1Database from "./d1-database.ts";
import * as EnrichmentQueue from "./enrichment-queue.ts";
import * as Kv from "./kv.ts";
import * as LinkEvents from "./link-events.ts";
import * as SeeLaterConfig from "./seelater-config.ts";
import * as Vectors from "./vectors.ts";

export interface PlatformEnv extends SeeLaterConfig.Env {
  readonly DB: D1Database;
  readonly ENRICHMENT_QUEUE: Queue<typeof EnrichmentQueue.EnrichmentMessage.Encoded>;
  readonly VECTORS: Vectorize;
  readonly BLOBS: R2Bucket;
  readonly KV: KVNamespace;
  readonly AI: Ai;
  readonly LINK_EVENTS: DurableObjectNamespace;
}

export type Services =
  | D1Database.Database
  | EnrichmentQueue.EnrichmentQueue
  | Vectors.Vectors
  | Blobs.Blobs
  | Kv.Kv
  | Ai.Ai
  | LinkEvents.LinkEvents
  | SeeLaterConfig.SeeLaterConfig;

export const layer = (
  env: PlatformEnv,
): Layer.Layer<Services, SeeLaterConfig.SeeLaterConfigError> =>
  Layer.mergeAll(
    D1Database.layer(env.DB),
    EnrichmentQueue.layer(env.ENRICHMENT_QUEUE),
    Vectors.layer(env.VECTORS),
    Blobs.layer(env.BLOBS),
    Kv.layer(env.KV),
    Ai.layer(env.AI),
    LinkEvents.layer(env.LINK_EVENTS),
    SeeLaterConfig.layerFromEnv(env),
  );
