import * as Ai from "@seelater/backend-platform/ai";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as Security from "@seelater/contracts-api/security";
import type * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import * as SearchRepo from "./search-repo.ts";

export const candidates = 20;

export const semanticSearch = (
  q: string,
  filters: SearchRepo.SearchFilters,
  limit: number,
): Effect.Effect<
  ReadonlyArray<SearchRepo.RankedLink>,
  D1Database.DatabaseError | Ai.AiError | Vectors.VectorsError,
  SearchRepo.SearchRepo | Ai.Ai | Vectors.Vectors | Security.CurrentUser
> =>
  Effect.gen(function* () {
    const user = yield* Security.CurrentUser;
    const [embedding] = yield* Ai.Ai.use((ai) => ai.embed([q]));
    if (embedding === undefined) return [];
    const matches = yield* Vectors.Vectors.use((vectors) =>
      vectors.query(embedding, { topK: candidates, filter: { [Vectors.userIdKey]: user.id } }),
    );
    const kept = yield* SearchRepo.SearchRepo.use((repo) =>
      repo.filterIds(
        matches.map((match) => match.id),
        filters,
      ),
    );
    const byId = new Map<string, Link.LinkId>(kept.map((id) => [id, id]));
    return matches
      .flatMap((match) => {
        const linkId = byId.get(match.id);
        return linkId === undefined || match.score <= 0 ? [] : [{ linkId, score: match.score }];
      })
      .slice(0, limit);
  }).pipe(Effect.withSpan("semanticSearch"));
