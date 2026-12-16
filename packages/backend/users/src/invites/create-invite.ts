import * as Invite from "@seelater/contracts-domain/invite";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";
import * as RequireOwner from "../members/require-owner.ts";
import * as SecretHash from "../secret-hash.ts";
import * as InvitesRepo from "./invites-repo.ts";

export const tokenBytes = 32;

export const createInvite = Effect.gen(function* () {
  yield* RequireOwner.requireOwner;
  const repo = yield* InvitesRepo.InvitesRepo;
  const token = Invite.InviteToken.make(
    Base64Url.encode(crypto.getRandomValues(new Uint8Array(tokenBytes))),
  );
  const createdAt = yield* DateTime.now;
  const invite = yield* repo.insert({
    id: Invite.InviteId.make(crypto.randomUUID()),
    tokenHash: yield* SecretHash.hash(token),
    createdAt,
    expiresAt: DateTime.add(createdAt, { days: Invite.inviteTtlDays }),
  });
  return { ...invite, token } satisfies Invite.CreatedInvite;
}).pipe(Effect.withSpan("createInvite"));
