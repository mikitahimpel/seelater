import * as RegisterDevice from "@seelater/backend-tabs/register-device";
import * as SecretHash from "@seelater/backend-users/secret-hash";
import * as Security from "@seelater/contracts-api/security";
import type * as SignInGroup from "@seelater/contracts-api/sign-in";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as CreateApiToken from "../api-tokens/create-api-token.ts";
import * as AppHandoffsStore from "./app-handoffs-store.ts";
import * as Pkce from "./pkce.ts";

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

const registerWithToken = (deviceName: string) =>
  Effect.gen(function* () {
    const device = yield* RegisterDevice.registerDevice({ name: deviceName, kind: "ios" });
    return yield* CreateApiToken.createApiToken(device.id);
  }).pipe(Effect.catchTag("DatabaseError", Effect.die));
