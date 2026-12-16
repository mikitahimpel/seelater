import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as Api from "@seelater/contracts-api/api";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import type * as DigestsRepo from "./digests-repo.ts";
import * as GetLatestDigest from "./get-latest-digest.ts";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "digest", (handlers) =>
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<DigestsRepo.DigestsRepo>();
    return handlers.handle("latest", () =>
      GetLatestDigest.getLatestDigest.pipe(
        Effect.provideContext(context),
        Effect.catchTag("DatabaseError", Effect.die),
      ),
    );
  }),
);
