import * as Security from "@seelater/contracts-api/security";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";

export const capture = <R>(): Effect.Effect<
  Context.Context<Exclude<R, Security.CurrentUser | Security.CurrentPrincipal>>,
  never,
  R
> => Effect.map(Effect.context<R>(), Context.omit(Security.CurrentUser, Security.CurrentPrincipal));
