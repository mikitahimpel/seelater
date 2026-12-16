import * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as EnrichmentRepo from "./enrichment-repo.ts";

export interface Options {
  readonly limit: number;
}

export const defaultOptions: Options = { limit: 25 };

export const requeueBackfill = (
  options: Options = defaultOptions,
): Effect.Effect<
  number,
  D1Database.DatabaseError | EnrichmentQueue.EnrichmentQueueError,
  EnrichmentRepo.EnrichmentRepo | EnrichmentQueue.EnrichmentQueue | Security.CurrentUser
> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const queue = yield* EnrichmentQueue.EnrichmentQueue;
    const { maxRequeues } = yield* EnrichPolicy.EnrichPolicy;
    const ids = yield* repo.takeBackfill({
      metadataVersion: EnrichPolicy.metadataVersion,
      limit: options.limit,
      maxRequeues,
    });
    yield* queue.sendBatch(ids.map((linkId) => ({ linkId, task: "metadata" as const })));
    if (ids.length > 0) yield* Effect.log(`enrichment: queued ${ids.length} metadata backfills`);
    return ids.length;
  }).pipe(Effect.withSpan("requeueBackfill"));
