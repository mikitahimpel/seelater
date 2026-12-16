import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as Api from "@seelater/contracts-api/api";
import * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as HttpServerResponse from "effect/http/HttpServerResponse";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import * as Redacted from "effect/Redacted";
import * as EndSession from "./end-session.ts";
import type * as SessionsRepo from "./sessions-repo.ts";

export const cookieOptions = {
  httpOnly: true,
  secure: true,
  sameSite: "lax",
  path: "/",
} as const;

export const clientIpHeader = "cf-connecting-ip";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "auth", (handlers) =>
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<SessionsRepo.SessionsRepo>();
    const withContext = Effect.provideContext(context);

    return handlers
      .handle("me", () => Effect.service(Security.CurrentPrincipal))
      .handle("logout", ({ request }) =>
        Effect.gen(function* () {
          const session = request.cookies[Security.sessionCookieName];
          if (session !== undefined && session !== "") {
            yield* EndSession.endSession(Redacted.make(session)).pipe(withContext, Effect.orDie);
          }
          return yield* HttpServerResponse.empty({ status: 204 }).pipe(
            HttpServerResponse.expireCookie(Security.sessionCookieName, cookieOptions),
            Effect.orDie,
          );
        }),
      );
  }),
);
