import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import type * as Pairing from "@seelater/contracts-domain/pairing";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as CreateApiToken from "../api-tokens/create-api-token.ts";
import * as ApprovePairing from "./approve-pairing.ts";
import * as PairingsRepo from "./pairings-repo.ts";

export const claimPairing = Effect.fn("claimPairing")(function* (code: Pairing.PairingCode) {
  const pairings = yield* PairingsRepo.PairingsRepo;
  const taken = yield* pairings.take(yield* ApprovePairing.hashCode(code), yield* DateTime.now);
  if (Option.isNone(taken)) {
    return yield* new Errors.NotFound({ resource: "pairing", id: "code" });
  }
  return yield* CreateApiToken.createApiToken(taken.value.deviceId).pipe(
    Effect.provideService(Security.CurrentUser, taken.value.user),
  );
});
