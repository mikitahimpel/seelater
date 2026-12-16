import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Members from "@seelater/contracts-api/members";
import type * as Invite from "@seelater/contracts-domain/invite";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const ownerId = User.UserId.make("owner");

export interface Identity {
  readonly provider: SignIn.AccountProvider;
  readonly subject: string;
  readonly label: string;
}

export interface NewMember {
  readonly id: User.UserId;
  readonly displayName: string;
  readonly dailyAiQuota: User.DailyAiQuota;
  readonly identity?: Identity;
  readonly inviteId: Invite.InviteId;
  readonly now: DateTime.Utc;
  readonly also?: ReadonlyArray<D1Database.Statement>;
}

export const StoredIdentity = Schema.Struct({
  provider: SignIn.AccountProvider,
  subject: Schema.String,
  label: Schema.NullOr(Schema.String),
  createdAt: Schema.DateTimeUtcFromString,
});
export type StoredIdentity = typeof StoredIdentity.Type;

export class UsersRepo extends Context.Service<
  UsersRepo,
  {
    readonly findById: (
      id: User.UserId,
    ) => Effect.Effect<Option.Option<User.User>, D1Database.DatabaseError>;
    readonly findByIdentity: (
      provider: Identity["provider"],
      subject: string,
    ) => Effect.Effect<Option.Option<User.User>, D1Database.DatabaseError>;
    readonly list: Effect.Effect<ReadonlyArray<Members.Member>, D1Database.DatabaseError>;
    readonly listAll: Effect.Effect<
      ReadonlyArray<{ readonly id: User.UserId; readonly role: User.UserRole }>,
      D1Database.DatabaseError
    >;
    readonly createMember: (member: NewMember) => Effect.Effect<boolean, D1Database.DatabaseError>;
    readonly listIdentities: (
      userId: User.UserId,
    ) => Effect.Effect<ReadonlyArray<StoredIdentity>, D1Database.DatabaseError>;
    readonly linkIdentity: (
      userId: User.UserId,
      identity: Identity,
      now: DateTime.Utc,
    ) => Effect.Effect<boolean, D1Database.DatabaseError>;
    readonly claimOwner: (
      identity: Identity,
      now: DateTime.Utc,
    ) => Effect.Effect<boolean, D1Database.DatabaseError>;
    readonly unlinkIdentity: (
      userId: User.UserId,
      provider: SignIn.AccountProvider,
      subject: string,
    ) => Effect.Effect<boolean, D1Database.DatabaseError>;
  }
>()("@seelater/backend-users/UsersRepo") {}

const userColumns = `u.id, u.display_name AS displayName, u.role, u.created_at AS createdAt,
  u.daily_ai_quota AS dailyAiQuota`;

const RoleRow = Schema.Struct({ id: User.UserId, role: User.UserRole });

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);
  const findById = (id: User.UserId) =>
    D1Database.queryFirst(User.User)(
      D1Database.statement(`SELECT ${userColumns} FROM users u WHERE u.id = ?`, id),
    ).pipe(provide);
  return UsersRepo.of({
    findById,
    findByIdentity: (provider, subject) =>
      D1Database.queryFirst(User.User)(
        D1Database.statement(
          `SELECT ${userColumns} FROM user_identities i JOIN users u ON u.id = i.user_id
            WHERE i.provider = ? AND i.subject = ?`,
          provider,
          subject,
        ),
      ).pipe(provide),
    list: D1Database.query(Members.Member)(
      D1Database.statement(
        `SELECT ${userColumns},
            (SELECT COUNT(*) FROM links l WHERE l.user_id = u.id) AS links
          FROM users u ORDER BY u.role = 'owner' DESC, u.created_at, u.id`,
      ),
    ).pipe(provide),
    listAll: D1Database.query(RoleRow)(
      D1Database.statement(
        "SELECT id, role FROM users ORDER BY role = 'owner' DESC, created_at, id",
      ),
    ).pipe(provide),
    createMember: Effect.fn("UsersRepo.createMember")(function* (member) {
      const now = DateTime.formatIso(member.now);
      const { identity } = member;
      yield* db.batch([
        D1Database.sql`INSERT INTO users (id, display_name, role, daily_ai_quota, created_at)
          SELECT ${member.id}, ${member.displayName}, 'member', ${member.dailyAiQuota}, ${now}
          WHERE EXISTS (SELECT 1 FROM invites WHERE id = ${member.inviteId}
              AND accepted_at IS NULL AND revoked_at IS NULL AND expires_at > ${now})
            AND NOT EXISTS (SELECT 1 FROM user_identities
              WHERE provider = ${identity?.provider ?? ""} AND subject = ${identity?.subject ?? ""})`,
        D1Database.sql`UPDATE invites SET accepted_at = ${now}, accepted_by = ${member.id}
          WHERE id = ${member.inviteId} AND accepted_at IS NULL
            AND EXISTS (SELECT 1 FROM users WHERE id = ${member.id})`,
        ...(identity === undefined
          ? []
          : [
              D1Database.sql`INSERT INTO user_identities (provider, subject, user_id, label, created_at)
                SELECT ${identity.provider}, ${identity.subject}, ${member.id}, ${identity.label},
                  ${now}
                WHERE EXISTS (SELECT 1 FROM users WHERE id = ${member.id})`,
            ]),
        ...(member.also ?? []),
      ]);
      return Option.isSome(yield* findById(member.id));
    }),
    listIdentities: (userId) =>
      D1Database.query(StoredIdentity)(
        D1Database.statement(
          `SELECT provider, subject, label, created_at AS createdAt FROM user_identities
            WHERE user_id = ? ORDER BY created_at, provider, subject`,
          userId,
        ),
      ).pipe(provide),
    linkIdentity: (userId, identity, now) =>
      db
        .run(
          D1Database.sql`INSERT OR IGNORE INTO user_identities
              (provider, subject, user_id, label, created_at)
            VALUES (${identity.provider}, ${identity.subject}, ${userId}, ${identity.label},
              ${DateTime.formatIso(now)})`,
        )
        .pipe(Effect.map((result) => result.changes > 0)),
    claimOwner: (identity, now) =>
      db
        .run(
          D1Database.sql`INSERT OR IGNORE INTO user_identities
              (provider, subject, user_id, label, created_at)
            SELECT ${identity.provider}, ${identity.subject}, ${ownerId}, ${identity.label},
              ${DateTime.formatIso(now)}
            WHERE NOT EXISTS (SELECT 1 FROM user_identities WHERE user_id = ${ownerId})
              AND NOT EXISTS (SELECT 1 FROM passkeys WHERE user_id = ${ownerId})`,
        )
        .pipe(Effect.map((result) => result.changes > 0)),
    unlinkIdentity: (userId, provider, subject) =>
      db
        .run(
          D1Database.sql`DELETE FROM user_identities
            WHERE user_id = ${userId} AND provider = ${provider} AND subject = ${subject}`,
        )
        .pipe(Effect.map((result) => result.changes > 0)),
  });
});

export const layer: Layer.Layer<UsersRepo, never, D1Database.Database> =
  Layer.effect(UsersRepo)(make);
