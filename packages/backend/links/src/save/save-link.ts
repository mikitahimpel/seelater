import type * as Security from "@seelater/contracts-api/security";
import type * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import * as SaveLinksBatch from "./save-links-batch.ts";
import * as SaveRateLimiter from "./save-rate-limiter.ts";

export const saveLink = Effect.fn("saveLink")(function* (
  principal: Security.Principal,
  input: Link.SaveLinkInput,
) {
  const limiter = yield* SaveRateLimiter.SaveRateLimiter;
  yield* limiter.consume;
  const [stored] = yield* SaveLinksBatch.storeLinks(principal, [input]);
  if (stored === undefined) return yield* Effect.die(new Error("saveLinks returned no link"));
  return { ...stored.link, created: stored.created };
});
