import type * as D1Database from "@seelater/backend-platform/d1-database";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as EnrichmentRepo from "./enrichment-repo.ts";

export interface Options {
  readonly limit: number;
  readonly chunkSize: number;
}

export const defaultOptions: Options = { limit: 1_000, chunkSize: 100 };

const chunks = <A>(items: ReadonlyArray<A>, size: number): Array<ReadonlyArray<A>> => {
  const out: Array<ReadonlyArray<A>> = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
};

export const backfillVectors = (
  options: Options = defaultOptions,
): Effect.Effect<
  number,
  D1Database.DatabaseError | Vectors.VectorsError,
  EnrichmentRepo.EnrichmentRepo | Vectors.Vectors | Security.CurrentUser
> =>
  Effect.gen(function* () {
    const user = yield* Security.CurrentUser;
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const vectors = yield* Vectors.Vectors;
    const ids = yield* repo.findVectorBackfill({
      vectorVersion: EnrichPolicy.vectorVersion,
      limit: options.limit,
    });
    for (const chunk of chunks(ids, options.chunkSize)) {
      const stored: Array<Vectors.Vector> = [];
      for (const part of chunks(chunk, Vectors.maxGetIds)) {
        stored.push(...(yield* vectors.getByIds(part)));
      }
      yield* vectors.upsert(
        stored.map((vector) => ({
          id: vector.id,
          values: vector.values,
          metadata: { ...vector.metadata, [Vectors.userIdKey]: user.id },
        })),
      );
      yield* repo.stampVectors(chunk, EnrichPolicy.vectorVersion);
    }
    if (ids.length > 0) {
      yield* Effect.log(`enrichment: wrote the user onto ${ids.length} vectors of ${user.id}`);
    }
    return ids.length;
  }).pipe(Effect.withSpan("backfillVectors"));
