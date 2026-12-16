import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as Invite from "@seelater/contracts-domain/invite";
import * as User from "@seelater/contracts-domain/user";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as SecretHash from "../secret-hash.ts";
import * as UsersRepo from "../users-repo.ts";
import * as InvitesRepo from "./invites-repo.ts";

export const findOpenInvite = Effect.fn("findOpenInvite")(function* (token: Invite.InviteToken) {
  const invites = yield* InvitesRepo.InvitesRepo;
  return yield* invites.findOpen(yield* SecretHash.hash(token), yield* DateTime.now);
});

export type SignUp =
  | UsersRepo.Identity
  | {
      readonly displayName: string;
      readonly also: (id: User.UserId) => ReadonlyArray<D1Database.Statement>;
      readonly id?: User.UserId;
    };

export const acceptInvite = Effect.fn("acceptInvite")(function* (
  token: Invite.InviteToken,
  signUp: SignUp,
) {
  const users = yield* UsersRepo.UsersRepo;
  const invite = yield* findOpenInvite(token);
  if (Option.isNone(invite)) return Option.none<User.User>();
  const id = ("id" in signUp ? signUp.id : undefined) ?? User.UserId.make(crypto.randomUUID());
  const name = "also" in signUp ? signUp.displayName : signUp.label;
  const created = yield* users.createMember({
    id,
    displayName: name.trim().slice(0, 100) || "Member",
    dailyAiQuota: User.defaultMemberDailyAiQuota,
    ...("also" in signUp ? { also: signUp.also(id) } : { identity: signUp }),
    inviteId: invite.value.id,
    now: yield* DateTime.now,
  });
  return created ? yield* users.findById(id) : Option.none<User.User>();
});
