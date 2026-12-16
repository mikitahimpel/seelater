import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Security from "@seelater/contracts-api/security";
import * as Device from "@seelater/contracts-domain/device";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const retentionDays = 90;

export class PairingsRepo extends Context.Service<
  PairingsRepo,
  {
    readonly approve: (pairing: {
      readonly codeHash: string;
      readonly device: Device.Device;
      readonly expiresAt: DateTime.Utc;
    }) => Effect.Effect<boolean, D1Database.DatabaseError, Security.CurrentUser>;
    readonly take: (
      codeHash: string,
      now: DateTime.Utc,
    ) => Effect.Effect<Option.Option<Taken>, D1Database.DatabaseError>;
  }
>()("@seelater/backend-auth/PairingsRepo") {}

const TakenRow = Schema.Struct({ deviceId: Device.DeviceId, userId: User.UserId });
const RoleRow = Schema.Struct({ role: User.UserRole });

export interface Taken {
  readonly deviceId: Device.DeviceId;
  readonly user: Security.CurrentUser["Service"];
}

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  return PairingsRepo.of({
    approve: (pairing) => {
      const exists = db
        .first(
          D1Database.sql`SELECT 1 AS found FROM device_pairings WHERE code_hash = ${pairing.codeHash}`,
        )
        .pipe(Effect.map(Option.isSome));
      const { device } = pairing;
      const write = (userId: User.UserId) =>
        db.batch([
          D1Database.sql`INSERT INTO devices (id, user_id, name, kind, mode, created_at)
            VALUES (${device.id}, ${userId}, ${device.name}, ${device.kind}, ${device.mode},
              ${DateTime.formatIso(device.createdAt)})`,
          D1Database.sql`INSERT INTO device_pairings (code_hash, user_id, device_id, expires_at)
            VALUES (${pairing.codeHash}, ${userId}, ${device.id},
              ${DateTime.formatIso(pairing.expiresAt)})`,
        ]);
      return Effect.gen(function* () {
        const user = yield* Security.CurrentUser;
        if (yield* exists) return false;
        return yield* write(user.id).pipe(
          Effect.as(true),
          Effect.catchTag("DatabaseError", (error) =>
            Effect.flatMap(exists, (found) => (found ? Effect.succeed(false) : Effect.fail(error))),
          ),
        );
      });
    },
    take: (codeHash, now) =>
      Effect.gen(function* () {
        const iso = DateTime.formatIso(now);
        const purgeBefore = DateTime.formatIso(DateTime.subtract(now, { days: retentionDays }));
        yield* db.run(
          D1Database.sql`DELETE FROM device_pairings WHERE expires_at <= ${purgeBefore}`,
        );
        const taken = yield* D1Database.queryFirst(TakenRow)(
          D1Database.sql`UPDATE device_pairings SET claimed_at = ${iso}
            WHERE code_hash = ${codeHash} AND claimed_at IS NULL AND device_id IS NOT NULL
              AND expires_at > ${iso}
            RETURNING device_id AS deviceId, user_id AS userId`,
        );
        if (Option.isNone(taken)) return Option.none<Taken>();
        const { deviceId, userId } = taken.value;
        const role = yield* D1Database.queryFirst(RoleRow)(
          D1Database.sql`SELECT role FROM users WHERE id = ${userId}`,
        );
        return Option.map(role, (row) => ({ deviceId, user: { id: userId, role: row.role } }));
      }).pipe(Effect.provideService(D1Database.Database, db)),
  });
});

export const layer: Layer.Layer<PairingsRepo, never, D1Database.Database> =
  Layer.effect(PairingsRepo)(make);
