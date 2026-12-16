import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import { SeeLaterApiClient } from "@seelater/web-api-client/seelater-api-client";
import * as WebPlatform from "@seelater/web-platform/live";
import * as PageNavigation from "@seelater/web-platform/page-navigation";
import * as Passkeys from "@seelater/web-platform/passkeys";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Reactivity from "effect/reactivity/Reactivity";

export const methods = ApiAtoms.query(["signIn"], (client) => client.signIn.methods());

export const count = SignIn.count;

export const passkeys: Atom.Writable<Layer.Layer<Passkeys.Passkeys>> = Atom.make(
  WebPlatform.layerPasskeys,
).pipe(Atom.keepAlive);

export type AddOutcome = "added" | "cancelled" | "exists" | "unsupported" | "failed";

export const addPasskey = SeeLaterApiClient.runtime.fn<void>()((_, get) =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient;
    const authenticator = yield* Passkeys.Passkeys;
    const challenge = yield* client.signIn.passkeyAddOptions();
    const credential = yield* authenticator.create(challenge.options);
    yield* client.signIn.passkeyAdd({
      payload: { challengeId: challenge.challengeId, credential: credential as never },
    });
    return "added" as AddOutcome;
  }).pipe(
    Reactivity.mutation(["signIn"]),
    Effect.provide(get(passkeys)),
    Effect.catch((error: unknown) => {
      const reason = (error as { readonly reason?: unknown } | null)?.reason;
      const tag = (error as { readonly _tag?: unknown } | null)?._tag;
      if (tag === "PasskeyError" && reason === "Cancelled")
        return Effect.succeed<AddOutcome>("cancelled");
      if ((tag === "PasskeyError" && reason === "Exists") || tag === "Conflict") {
        return Effect.succeed<AddOutcome>("exists");
      }
      if (tag === "PasskeyError" && reason === "Unsupported") {
        return Effect.succeed<AddOutcome>("unsupported");
      }
      return Effect.succeed<AddOutcome>("failed");
    }),
  ),
);

export const removePasskey = ApiAtoms.mutation(["signIn"], (client, id: SignIn.PasskeyId) =>
  client.signIn.passkeyRemove({ params: { id } }),
);

export const removeAccount = ApiAtoms.mutation(["signIn"], (client, id: SignIn.AccountId) =>
  client.signIn.accountRemove({ params: { id } }),
);

export const linkGoogle = ApiAtoms.mutation([], (client) =>
  client.signIn
    .googleLink({ payload: { redirect: "/settings/account" } })
    .pipe(Effect.tap(({ url }) => Effect.sync(() => PageNavigation.navigateTo(url)))),
);
