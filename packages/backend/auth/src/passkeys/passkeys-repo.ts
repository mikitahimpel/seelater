import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Security from "@seelater/contracts-api/security";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import type * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const StoredPasskey = Schema.Struct({
  id: SignIn.PasskeyId,
  userId: User.UserId,
  publicKey: Schema.String,
  counter: Schema.Int,
  transports: Schema.NullOr(Schema.String),
  synced: Schema.Boolean,
  name: SignIn.PasskeyName,
  createdAt: Schema.DateTimeUtcFromString,
  lastUsedAt: Schema.NullOr(Schema.DateTimeUtcFromString),
});
export type StoredPasskey = typeof StoredPasskey.Type;

export type NewPasskey = Omit<StoredPasskey, "lastUsedAt">;

const Row = Schema.Struct({ ...StoredPasskey.fields, synced: Schema.BooleanFromBit });

const columns = `id, user_id AS userId, public_key AS publicKey, counter, transports, synced, name,
  created_at AS createdAt, last_used_at AS lastUsedAt`;

export const toPasskey = (row: StoredPasskey): SignIn.Passkey => ({
  id: row.id,
  name: row.name,
  createdAt: row.createdAt,
  lastUsedAt: row.lastUsedAt,
  synced: row.synced,
});

export const insertStatement = (passkey: NewPasskey): D1Database.Statement =>
  D1Database.sql`INSERT INTO passkeys
      (id, user_id, public_key, counter, transports, synced, name, created_at)
    SELECT ${passkey.id}, ${passkey.userId}, ${passkey.publicKey}, ${passkey.counter},
      ${passkey.transports}, ${passkey.synced ? 1 : 0}, ${passkey.name},
      ${DateTime.formatIso(passkey.createdAt)}
    WHERE EXISTS (SELECT 1 FROM users WHERE id = ${passkey.userId})
      AND NOT EXISTS (SELECT 1 FROM passkeys WHERE id = ${passkey.id})`;

export class PasskeysRepo extends Context.Service<
  PasskeysRepo,
  {
    readonly find: (
      id: string,
    ) => Effect.Effect<Option.Option<StoredPasskey>, D1Database.DatabaseError>;
    readonly list: Effect.Effect<
      ReadonlyArray<StoredPasskey>,
      D1Database.DatabaseError,
      Security.CurrentUser
    >;
    readonly insert: (
      passkey: Omit<NewPasskey, "userId">,
    ) => Effect.Effect<boolean, D1Database.DatabaseError, Security.CurrentUser>;
    readonly remove: (
      id: SignIn.PasskeyId,
    ) => Effect.Effect<boolean, D1Database.DatabaseError, Security.CurrentUser>;
    readonly touch: (
      passkey: Pick<StoredPasskey, "id" | "userId">,
      counter: number,
      at: DateTime.Utc,
    ) => Effect.Effect<void, D1Database.DatabaseError>;
  }
>()("@seelater/backend-auth/PasskeysRepo") {}

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);
  return PasskeysRepo.of({
    find: (id) =>
      D1Database.queryFirst(Row)(
        D1Database.statement(`SELECT ${columns} FROM passkeys WHERE id = ?`, id),
      ).pipe(provide),
    list: Effect.gen(function* () {
      const user = yield* Security.CurrentUser;
      return yield* D1Database.query(Row)(
        D1Database.statement(
          `SELECT ${columns} FROM passkeys WHERE user_id = ? ORDER BY created_at, id`,
          user.id,
        ),
      ).pipe(provide);
    }),
    insert: (passkey) =>
      Effect.gen(function* () {
        const user = yield* Security.CurrentUser;
        const result = yield* db.run(insertStatement({ ...passkey, userId: user.id }));
        return result.changes > 0;
      }),
    remove: (id) =>
      Effect.gen(function* () {
        const user = yield* Security.CurrentUser;
        const result = yield* db.run(
          D1Database.sql`DELETE FROM passkeys WHERE id = ${id} AND user_id = ${user.id}`,
        );
        return result.changes > 0;
      }),
    touch: (passkey, counter, at) =>
      db
        .run(
          D1Database.sql`UPDATE passkeys SET counter = ${counter},
              last_used_at = ${DateTime.formatIso(at)}
            WHERE id = ${passkey.id} AND user_id = ${passkey.userId}`,
        )
        .pipe(Effect.asVoid),
  });
});

export const layer: Layer.Layer<PasskeysRepo, never, D1Database.Database> =
  Layer.effect(PasskeysRepo)(make);
