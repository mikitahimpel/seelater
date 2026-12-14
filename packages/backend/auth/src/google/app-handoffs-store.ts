import * as D1Database from "@stash/backend-platform/d1-database";
import type * as Security from "@stash/contracts-api/security";
import * as SignInGroup from "@stash/contracts-api/sign-in";
import * as User from "@stash/contracts-domain/user";
import * as Clock from "effect/Clock";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

// The handoff codes of Google sign-ins the iPhone app started (`google_app_handoffs` in D1). A
// code is minted when Google's callback signed a user in, kept as its hash with the user and the
// app's PKCE challenge for `appHandoffTtlSeconds`, and taken once, strictly, with one
// `DELETE ... RETURNING`. The caller is the app, which has only the code: the code says whose it
// is, like a pairing code.

/** A taken handoff: who signed in, and the challenge the verifier must match. */
export interface Taken {
  readonly user: Security.CurrentUser["Service"];
  readonly codeChallenge: string;
}

export class AppHandoffsStore extends Context.Service<
  AppHandoffsStore,
  {
    readonly put: (handoff: {
      readonly codeHash: string;
      readonly userId: User.UserId;
      readonly codeChallenge: string;
    }) => Effect.Effect<void>;
    /** The handoff of `codeHash`, once, if it has not expired and its user still exists. */
    readonly take: (codeHash: string) => Effect.Effect<Option.Option<Taken>>;
  }
>()("@stash/backend-auth/AppHandoffsStore") {}

const TakenRow = Schema.Struct({
  userId: User.UserId,
  codeChallenge: Schema.String,
  expiresAt: Schema.Number,
});
const RoleRow = Schema.Struct({ role: User.UserRole });

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const ttlMillis = SignInGroup.appHandoffTtlSeconds * 1000;
  return AppHandoffsStore.of({
    put: (handoff) =>
      Effect.gen(function* () {
        const now = yield* Clock.currentTimeMillis;
        yield* db.batch([
          D1Database.sql`DELETE FROM google_app_handoffs WHERE expires_at <= ${now}`,
          D1Database.sql`INSERT INTO google_app_handoffs
              (code_hash, user_id, code_challenge, expires_at)
            VALUES (${handoff.codeHash}, ${handoff.userId}, ${handoff.codeChallenge},
              ${now + ttlMillis})`,
        ]);
      }).pipe(Effect.orDie),
    take: (codeHash) =>
      Effect.gen(function* () {
        const row = yield* D1Database.queryFirst(TakenRow)(
          D1Database.sql`DELETE FROM google_app_handoffs WHERE code_hash = ${codeHash}
            RETURNING user_id AS userId, code_challenge AS codeChallenge,
              expires_at AS expiresAt`,
        );
        if (Option.isNone(row)) return Option.none<Taken>();
        const { userId, codeChallenge, expiresAt } = row.value;
        if (expiresAt <= (yield* Clock.currentTimeMillis)) return Option.none<Taken>();
        const role = yield* D1Database.queryFirst(RoleRow)(
          D1Database.sql`SELECT role FROM users WHERE id = ${userId}`,
        );
        return Option.map(role, (found) => ({
          user: { id: userId, role: found.role },
          codeChallenge,
        }));
      }).pipe(Effect.provideService(D1Database.Database, db), Effect.orDie),
  });
});

/** The store over the D1 `Database`. */
export const layer: Layer.Layer<AppHandoffsStore, never, D1Database.Database> =
  Layer.effect(AppHandoffsStore)(make);
