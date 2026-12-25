import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as Api from "@seelater/contracts-api/api";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import * as ApiTokensRepo from "../api-tokens/api-tokens-repo.ts";
import * as ApprovePairing from "./approve-pairing.ts";
import * as ClaimPairing from "./claim-pairing.ts";
import * as PairingsRepo from "./pairings-repo.ts";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "pairings", (handlers) =>
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<
      ApiTokensRepo.ApiTokensRepo | PairingsRepo.PairingsRepo
    >();
    return handlers
      .handle("approve", ({ payload }) =>
        ApprovePairing.approvePairing(payload.code, payload.name, payload.kind).pipe(
          Effect.provideContext(context),
          Effect.catchTag("DatabaseError", Effect.die),
        ),
      )
      .handle("claim", ({ payload }) =>
        ClaimPairing.claimPairing(payload.code).pipe(
          Effect.provideContext(context),
          Effect.catchTag("DatabaseError", Effect.die),
        ),
      );
  }),
);
