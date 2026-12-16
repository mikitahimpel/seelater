import * as Effect from "effect/Effect";
import * as ApiTokensRepo from "./api-tokens-repo.ts";

export const listApiTokens = ApiTokensRepo.ApiTokensRepo.use((repo) => repo.list).pipe(
  Effect.withSpan("listApiTokens"),
);
