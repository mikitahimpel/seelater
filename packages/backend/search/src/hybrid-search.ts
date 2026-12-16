import type * as Ai from "@seelater/backend-platform/ai";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as Vectors from "@seelater/backend-platform/vectors";
import type * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as KeywordSearch from "./keyword-search.ts";
import type * as SearchRepo from "./search-repo.ts";
import * as SemanticSearch from "./semantic-search.ts";

export const rrfK = 60;

export const fuse = (
  rankings: ReadonlyArray<ReadonlyArray<SearchRepo.RankedLink>>,
  k: number = rrfK,
): ReadonlyArray<SearchRepo.RankedLink> => {
  const scores = new Map<SearchRepo.RankedLink["linkId"], number>();
  for (const ranking of rankings) {
    ranking.forEach(({ linkId }, index) => {
      scores.set(linkId, (scores.get(linkId) ?? 0) + 1 / (k + index + 1));
    });
  }
  return [...scores]
    .map(([linkId, score]) => ({ linkId, score }))
    .sort((a, b) => b.score - a.score || (a.linkId < b.linkId ? -1 : a.linkId > b.linkId ? 1 : 0));
};

export const hybridSearch = (
  q: string,
  filters: SearchRepo.SearchFilters,
  limit: number,
): Effect.Effect<
  ReadonlyArray<SearchRepo.RankedLink>,
  D1Database.DatabaseError,
  SearchRepo.SearchRepo | Ai.Ai | Vectors.Vectors | Security.CurrentUser
> =>
  Effect.all(
    [
      KeywordSearch.keywordSearch(q, filters, SemanticSearch.candidates),
      SemanticSearch.semanticSearch(q, filters, SemanticSearch.candidates).pipe(
        Effect.catchTags({
          AiError: (error) => fallback(error),
          VectorsError: (error) => fallback(error),
        }),
      ),
    ],
    { concurrency: "unbounded" },
  ).pipe(
    Effect.map((rankings) => fuse(rankings).slice(0, limit)),
    Effect.withSpan("hybridSearch"),
  );

const fallback = (error: Ai.AiError | Vectors.VectorsError) =>
  Effect.logWarning("semantic search failed; answering with keyword results", error._tag).pipe(
    Effect.as<ReadonlyArray<SearchRepo.RankedLink>>([]),
  );
