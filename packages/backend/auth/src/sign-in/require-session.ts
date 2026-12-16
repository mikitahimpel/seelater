import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Effect from "effect/Effect";
import type * as HttpServerRequest from "effect/http/HttpServerRequest";

export const requireSession = (request: HttpServerRequest.HttpServerRequest) =>
  Effect.gen(function* () {
    const principal = yield* Security.CurrentPrincipal;
    const bearer = request.headers["authorization"];
    const session = request.cookies[Security.sessionCookieName];
    if (principal.kind !== "user" || (bearer !== undefined && bearer !== "") || !session) {
      return yield* new Errors.Forbidden({
        message: "Sign-in methods can only be changed from the web app",
      });
    }
    return yield* Security.CurrentUser;
  });
