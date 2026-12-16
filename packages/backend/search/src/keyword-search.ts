import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as SearchRepo from "./search-repo.ts";

export const toFtsQuery = (text: string): string =>
  (text.toLowerCase().match(/[\p{L}\p{M}\p{N}]+/gu) ?? []).map((word) => `"${word}"*`).join(" OR ");

export const keywordSearch = (
  q: string,
  filters: SearchRepo.SearchFilters,
  limit: number,
): Effect.Effect<
  ReadonlyArray<SearchRepo.RankedLink>,
  D1Database.DatabaseError,
  SearchRepo.SearchRepo | Security.CurrentUser
> => {
  const match = toFtsQuery(q);
  return match === ""
    ? Effect.succeed([])
    : SearchRepo.SearchRepo.use((repo) => repo.keyword(match, filters, limit)).pipe(
        Effect.withSpan("keywordSearch"),
      );
};
