import * as SignInGroup from "@seelater/contracts-api/sign-in";
import type * as Invite from "@seelater/contracts-domain/invite";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as ApiBaseUrl from "@seelater/web-api-client/api-base-url";
import { SeeLaterApiClient } from "@seelater/web-api-client/seelater-api-client";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Passkeys from "@seelater/web-platform/passkeys";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";

export const providers = ApiAtoms.query(["auth"], (client) => client.signIn.providers());

export const passkeys: Atom.Writable<Layer.Layer<Passkeys.Passkeys>> = Atom.make(
  WebPlatform.layerPasskeys,
).pipe(Atom.keepAlive);

export type PasskeyOutcome =
  | "signedIn"
  | "cancelled"
  | "unknown"
  | "exists"
  | "unsupported"
  | "closed"
  | "rateLimited"
  | "failed";

const fromPasskeyError = (error: Passkeys.PasskeyError): PasskeyOutcome => {
  switch (error.reason) {
    case "Cancelled":
      return "cancelled";
    case "Exists":
      return "exists";
    case "Unsupported":
      return "unsupported";
    case "Failed":
      return "failed";
  }
};

export const outcomeOf = <A, R>(
  ceremony: Effect.Effect<A, unknown, R>,
): Effect.Effect<PasskeyOutcome, never, R> =>
  ceremony.pipe(
    Effect.as<PasskeyOutcome>("signedIn"),
    Effect.catch((error: unknown) => {
      const tag = (error as { readonly _tag?: unknown } | null)?._tag;
      if (tag === "PasskeyError") return Effect.succeed(fromPasskeyError(error as never));
      if (tag === "LoginNotAllowed") return Effect.succeed<PasskeyOutcome>("unknown");
      if (tag === "NotFound") return Effect.succeed<PasskeyOutcome>("closed");
      if (tag === "RateLimited") return Effect.succeed<PasskeyOutcome>("rateLimited");
      return Effect.succeed<PasskeyOutcome>("failed");
    }),
  );

export const signInWithPasskey = SeeLaterApiClient.runtime.fn<void>()((_, get) =>
  outcomeOf(
    Effect.gen(function* () {
      const client = yield* SeeLaterApiClient;
      const authenticator = yield* Passkeys.Passkeys;
      const challenge = yield* client.signIn.passkeyOptions();
      const credential = yield* authenticator.get(challenge.options);
      yield* client.signIn.passkeySignIn({
        payload: { challengeId: challenge.challengeId, credential: credential as never },
      });
    }).pipe(Effect.provide(get(passkeys))),
  ),
);

export const signUpWithPasskey = SeeLaterApiClient.runtime.fn<Invite.InviteToken>()((invite, get) =>
  outcomeOf(
    Effect.gen(function* () {
      const client = yield* SeeLaterApiClient;
      const authenticator = yield* Passkeys.Passkeys;
      const challenge = yield* client.signIn.passkeySignUpOptions({ payload: { invite } });
      const credential = yield* authenticator.create(challenge.options);
      yield* client.signIn.passkeySignUp({
        payload: { challengeId: challenge.challengeId, invite, credential: credential as never },
      });
    }).pipe(Effect.provide(get(passkeys))),
  ),
);

export const googleStartUrl = (options: {
  readonly invite?: Invite.InviteToken | undefined;
  readonly redirect?: string | undefined;
}): string => {
  const query = new URLSearchParams();
  if (options.invite !== undefined) query.set("invite", options.invite);
  if (options.redirect !== undefined && options.redirect !== "/") {
    query.set("redirect", options.redirect);
  }
  const search = query.toString();
  return `${ApiBaseUrl.fromEnv}/auth/google/start${search === "" ? "" : `?${search}`}`;
};

export const googleErrorText = (code: unknown): string | undefined => {
  switch (code as SignInGroup.GoogleCallbackError) {
    case "google_denied":
      return "Google sign-in was cancelled.";
    case "google_expired":
      return "The Google sign-in took too long or was started elsewhere. Try again.";
    case "google_not_allowed":
      return "This Google account has no account in this seelater. Ask its owner for an invite link.";
    case "google_taken":
      return "This Google account already signs in another member of this seelater.";
    case "google_failed":
      return "Google answered something unexpected. Try again.";
    default:
      return undefined;
  }
};

export const errorParam = SignInGroup.callbackErrorParam;
