import * as Invite from "@seelater/contracts-domain/invite";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const CheckInvite = Schema.Struct({
  token: Invite.InviteToken,
}).annotate({ identifier: "CheckInvite" });
export type CheckInvite = typeof CheckInvite.Type;

export class InvitesGroup extends HttpApiGroup.make("invites")
  .add(
    HttpApiEndpoint.get("list", "/invites", {
      success: Schema.Array(Invite.Invite),
      error: ErrorStatuses.Forbidden,
    }).middleware(Security.Authorization),
    HttpApiEndpoint.post("create", "/invites", {
      success: Invite.CreatedInvite.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.Forbidden,
    }).middleware(Security.Authorization),
    HttpApiEndpoint.delete("revoke", "/invites/:id", {
      params: { id: Invite.InviteId },
      success: HttpApiSchema.NoContent,
      error: [ErrorStatuses.Forbidden, ErrorStatuses.NotFound, ErrorStatuses.Conflict],
    }).middleware(Security.Authorization),
  )
  .add(
    HttpApiEndpoint.post("check", "/invites/check", {
      payload: CheckInvite,
      success: Invite.OpenInvite,
      error: ErrorStatuses.NotFound,
    }),
  ) {}
