import * as Device from "@seelater/contracts-domain/device";
import type * as User from "@seelater/contracts-domain/user";
import { Context, Schema } from "effect";
import { HttpApiMiddleware, HttpApiSecurity } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";

export const UserPrincipal = Schema.Struct({
  kind: Schema.Literal("user"),
}).annotate({ identifier: "UserPrincipal" });
export type UserPrincipal = typeof UserPrincipal.Type;

export const DevicePrincipal = Schema.Struct({
  kind: Schema.Literal("device"),
  deviceId: Device.DeviceId,
}).annotate({ identifier: "DevicePrincipal" });
export type DevicePrincipal = typeof DevicePrincipal.Type;

export const Principal = Schema.Union([UserPrincipal, DevicePrincipal]).annotate({
  identifier: "Principal",
});
export type Principal = typeof Principal.Type;

export class CurrentPrincipal extends Context.Service<CurrentPrincipal, Principal>()(
  "@seelater/contracts-api/security/CurrentPrincipal",
) {}

export class CurrentUser extends Context.Service<
  CurrentUser,
  { readonly id: User.UserId; readonly role: User.UserRole }
>()("@seelater/contracts-api/security/CurrentUser") {}

export const sessionCookieName = "stash_session";

export class Authorization extends HttpApiMiddleware.Service<
  Authorization,
  { provides: CurrentPrincipal | CurrentUser }
>()("@seelater/contracts-api/security/Authorization", {
  requiredForClient: true,
  security: {
    bearer: HttpApiSecurity.bearer,
    session: HttpApiSecurity.apiKey({ key: sessionCookieName, in: "cookie" }),
  },
  error: ErrorStatuses.Unauthorized,
}) {}
