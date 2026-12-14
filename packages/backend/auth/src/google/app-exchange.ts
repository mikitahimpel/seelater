import * as RegisterDevice from "@stash/backend-tabs/register-device";
import * as SecretHash from "@stash/backend-users/secret-hash";
import * as Security from "@stash/contracts-api/security";
import type * as SignInGroup from "@stash/contracts-api/sign-in";
import * as Errors from "@stash/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as CreateApiToken from "../api-tokens/create-api-token.ts";
import * as AppHandoffsStore from "./app-handoffs-store.ts";
import * as Pkce from "./pkce.ts";

/**
 * The iPhone app trades the handoff code of its Google sign-in, and the PKCE verifier it kept in
 * memory, for a new `ios` device and that device's API token. The code is taken before the
 * verifier is checked, so a wrong verifier burns it too. `NotFound` for a code that is unknown,
 * used, expired, of a removed user, or with another verifier: the answer never says which.
 */
export const exchange = Effect.fn("googleExchange")(function* (input: SignInGroup.GoogleExchange) {
  const handoffs = yield* AppHandoffsStore.AppHandoffsStore;
  const notFound = new Errors.NotFound({ resource: "handoff", id: "code" });
  const taken = yield* handoffs.take(yield* SecretHash.hash(input.code));
  if (Option.isNone(taken)) return yield* notFound;
  const challenge = yield* Pkce.challengeOf(input.codeVerifier);
  if (challenge !== taken.value.codeChallenge) return yield* notFound;
  return yield* registerWithToken(input.deviceName).pipe(
    Effect.provideService(Security.CurrentUser, taken.value.user),
  );
});

/** Registers the current user's `ios` device and mints its token. */
const registerWithToken = (deviceName: string) =>
  Effect.gen(function* () {
    const device = yield* RegisterDevice.registerDevice({ name: deviceName, kind: "ios" });
    return yield* CreateApiToken.createApiToken(device.id);
  }).pipe(Effect.catchTag("DatabaseError", Effect.die));
