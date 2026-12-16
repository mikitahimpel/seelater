import type * as LinksGroup from "@seelater/contracts-api/links";
import * as Effect from "effect/Effect";
import * as LinksRepo from "../links-repo.ts";

export const listSpaces = Effect.fn("listSpaces")(function* () {
  const repo = yield* LinksRepo.LinksRepo;
  return { spaces: yield* repo.spaces } satisfies LinksGroup.Spaces;
});
