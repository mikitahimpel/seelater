import type * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import type * as Redacted from "effect/Redacted";

export interface Verified {
  readonly principal: Security.UserPrincipal;
  readonly user: Security.CurrentUser["Service"];
}

export class SessionVerifier extends Context.Service<
  SessionVerifier,
  {
    readonly verify: (
      session: Redacted.Redacted<string>,
    ) => Effect.Effect<Verified, Errors.Unauthorized>;
  }
>()("@seelater/backend-auth/SessionVerifier") {}

export const layerDenyAll: Layer.Layer<SessionVerifier> = Layer.succeed(SessionVerifier)({
  verify: () => Effect.fail(new Errors.Unauthorized({ message: "Sessions are not supported" })),
});
