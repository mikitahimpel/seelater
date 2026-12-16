import * as D1Database from "@seelater/backend-platform/d1-database";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import type * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const StoredSession = Schema.Struct({
  id: Schema.String,
  userId: User.UserId,
  method: SignIn.SignInMethod,
  createdAt: Schema.DateTimeUtcFromString,
  expiresAt: Schema.DateTimeUtcFromString,
});
export type StoredSession = typeof StoredSession.Type;

export const SessionWithRole = Schema.Struct({ ...StoredSession.fields, role: User.UserRole });
export type SessionWithRole = typeof SessionWithRole.Type;

export class SessionsRepo extends Context.Service<
  SessionsRepo,
  {
    readonly insert: (session: StoredSession) => Effect.Effect<void, D1Database.DatabaseError>;
    readonly find: (
      id: string,
    ) => Effect.Effect<Option.Option<SessionWithRole>, D1Database.DatabaseError>;
    readonly remove: (id: string) => Effect.Effect<void, D1Database.DatabaseError>;
  }
>()("@seelater/backend-auth/SessionsRepo") {}

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);
  return SessionsRepo.of({
    insert: (session) => {
      const createdAt = DateTime.formatIso(session.createdAt);
      const expiresAt = DateTime.formatIso(session.expiresAt);
      return db
        .run(
          D1Database.sql`INSERT INTO sessions
              (id, user_id, method, created_at, expires_at)
            VALUES (${session.id}, ${session.userId}, ${session.method}, ${createdAt},
              ${expiresAt})`,
        )
        .pipe(Effect.asVoid);
    },
    find: (id) =>
      D1Database.queryFirst(SessionWithRole)(
        D1Database.statement(
          `SELECT s.id, s.user_id AS userId, u.role, s.method,
              s.created_at AS createdAt, s.expires_at AS expiresAt
            FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.id = ?`,
          id,
        ),
      ).pipe(provide),
    remove: (id) =>
      db.run(D1Database.sql`DELETE FROM sessions WHERE id = ${id}`).pipe(Effect.asVoid),
  });
});

export const layer: Layer.Layer<SessionsRepo, never, D1Database.Database> =
  Layer.effect(SessionsRepo)(make);
