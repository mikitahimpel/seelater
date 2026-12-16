import { Schema } from "effect";
import * as User from "./user.ts";
import * as Timestamp from "./timestamp.ts";

export const InviteId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("InviteId"),
).annotate({ identifier: "InviteId" });
export type InviteId = typeof InviteId.Type;

export const InviteToken = Schema.String.pipe(
  Schema.check(
    Schema.isPattern(/^[A-Za-z0-9_-]{32,128}$/, {
      message: "Expected a base64url invite token of 32 to 128 characters",
    }),
  ),
  Schema.brand("InviteToken"),
).annotate({ identifier: "InviteToken" });
export type InviteToken = typeof InviteToken.Type;

export const inviteTtlDays = 7;

export const invitePath = "/invite/";

export const Invite = Schema.Struct({
  id: InviteId,
  createdAt: Timestamp.Timestamp,
  expiresAt: Timestamp.Timestamp,
  revokedAt: Schema.NullOr(Timestamp.Timestamp),
  acceptedAt: Schema.NullOr(Timestamp.Timestamp),
  acceptedBy: Schema.NullOr(User.UserId),
}).annotate({ identifier: "Invite" });
export type Invite = typeof Invite.Type;

export const CreatedInvite = Schema.Struct({
  ...Invite.fields,
  token: InviteToken,
}).annotate({ identifier: "CreatedInvite" });
export type CreatedInvite = typeof CreatedInvite.Type;

export const OpenInvite = Schema.Struct({
  expiresAt: Timestamp.Timestamp,
}).annotate({ identifier: "OpenInvite" });
export type OpenInvite = typeof OpenInvite.Type;
