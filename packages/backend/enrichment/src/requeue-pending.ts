import * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import * as AiQuota from "@seelater/backend-users/ai-quota";
import type * as Security from "@seelater/contracts-api/security";
import * as DateTime from "effect/DateTime";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as EnrichmentRepo from "./enrichment-repo.ts";

export interface Options {
  readonly minAge: Duration.Input;
  readonly limit: number;
}

export const defaultOptions: Options = { minAge: "15 minutes", limit: 100 };

export const requeuePending = (
  options: Options = defaultOptions,
): Effect.Effect<
  number,
  D1Database.DatabaseError | EnrichmentQueue.EnrichmentQueueError,
  | EnrichmentRepo.EnrichmentRepo
  | EnrichmentQueue.EnrichmentQueue
  | AiQuota.AiQuota
  | Security.CurrentUser
> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const queue = yield* EnrichmentQueue.EnrichmentQueue;
    const now = yield* DateTime.now;
    const before = DateTime.formatIso(DateTime.subtractDuration(now, options.minAge));
    const { maxRequeues } = yield* EnrichPolicy.EnrichPolicy;
    const quota = yield* AiQuota.AiQuota;
    const limit = Math.min(options.limit, AiQuota.remaining(yield* quota.usage));
    if (limit === 0) return 0;
    const ids = yield* repo.takePending({ before, limit, maxRequeues });
    yield* queue.sendBatch(ids.map((linkId) => ({ linkId })));
    if (ids.length > 0) yield* Effect.log(`enrichment: requeued ${ids.length} pending links`);
    return ids.length;
  }).pipe(Effect.withSpan("requeuePending"));
