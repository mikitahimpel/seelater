import {
  browserSupportsWebAuthn,
  startAuthentication,
  startRegistration,
} from "@simplewebauthn/browser";
import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

export type Json = { readonly [key: string]: unknown };

export type PasskeyErrorReason = "Unsupported" | "Cancelled" | "Exists" | "Failed";

export class PasskeyError extends Data.TaggedError("PasskeyError")<{
  readonly reason: PasskeyErrorReason;
  readonly cause?: unknown;
}> {}

export class Passkeys extends Context.Service<
  Passkeys,
  {
    readonly supported: Effect.Effect<boolean>;
    readonly create: (options: Json) => Effect.Effect<Json, PasskeyError>;
    readonly get: (options: Json) => Effect.Effect<Json, PasskeyError>;
  }
>()("@seelater/web-platform/Passkeys") {}

const reasonOf = (cause: unknown): PasskeyErrorReason => {
  const name = cause instanceof Error ? cause.name : "";
  const code = (cause as { readonly code?: unknown } | null)?.code;
  if (code === "ERROR_AUTHENTICATOR_PREVIOUSLY_REGISTERED" || name === "InvalidStateError") {
    return "Exists";
  }
  if (name === "NotAllowedError" || name === "AbortError" || code === "ERROR_CEREMONY_ABORTED") {
    return "Cancelled";
  }
  if (name === "NotSupportedError") return "Unsupported";
  return "Failed";
};

const ceremony = (run: () => Promise<unknown>) =>
  Effect.suspend(() =>
    browserSupportsWebAuthn()
      ? Effect.tryPromise({
          try: run,
          catch: (cause) => new PasskeyError({ reason: reasonOf(cause), cause }),
        }).pipe(Effect.map((answer) => JSON.parse(JSON.stringify(answer)) as Json))
      : Effect.fail(new PasskeyError({ reason: "Unsupported" })),
  );

export const layer: Layer.Layer<Passkeys> = Layer.succeed(Passkeys)({
  supported: Effect.sync(browserSupportsWebAuthn),
  create: (options) => ceremony(() => startRegistration({ optionsJSON: options as never })),
  get: (options) => ceremony(() => startAuthentication({ optionsJSON: options as never })),
});
