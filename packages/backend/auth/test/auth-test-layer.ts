import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Testing from "@seelater/backend-platform/testing";
import * as InvitesRepo from "@seelater/backend-users/invites-repo";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import type * as Security from "@seelater/contracts-api/security";
import * as Device from "@seelater/contracts-domain/device";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

export const deviceId = Device.DeviceId.make("device-zen-1");

export const memberDeviceId = Device.DeviceId.make("device-zen-member");

export const layerD1: Layer.Layer<D1Database.Database> = Layer.effectDiscard(
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    yield* db.batch([
      D1Database.sql`INSERT INTO devices (id, user_id, name, kind)
        VALUES (${deviceId}, ${Testing.owner.id}, ${"Synthetic Zen"}, ${"zen"})`,
      D1Database.sql`INSERT INTO devices (id, user_id, name, kind)
        VALUES (${memberDeviceId}, ${Testing.member.id}, ${"Member Zen"}, ${"zen"})`,
    ]);
  }).pipe(Effect.orDie),
).pipe(Layer.provideMerge(Testing.layerDatabase));

export const layerDatabase: Layer.Layer<
  D1Database.Database | UsersRepo.UsersRepo | InvitesRepo.InvitesRepo | Security.CurrentUser
> = Layer.mergeAll(UsersRepo.layer, InvitesRepo.layer, Testing.layerCurrentUser()).pipe(
  Layer.provideMerge(layerD1),
);
