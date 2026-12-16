import * as D1Database from "@seelater/backend-platform/d1-database";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Clock from "effect/Clock";
import * as Base64Url from "effect/encoding/Base64Url";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const Challenge = Schema.Union([
  Schema.Struct({ kind: Schema.Literal("sign-in"), challenge: Schema.String }),
  Schema.Struct({
    kind: Schema.Literal("sign-up"),
    challenge: Schema.String,
    userId: User.UserId,
    inviteHash: Schema.String,
  }),
  Schema.Struct({ kind: Schema.Literal("add"), challenge: Schema.String, userId: User.UserId }),
]);
export type Challenge = typeof Challenge.Type;

const Json = Schema.fromJsonString(Challenge);

export const ttlSeconds = 300;

export class PasskeyChallenges extends Context.Service<
  PasskeyChallenges,
  {
    readonly put: (challenge: Challenge) => Effect.Effect<SignIn.ChallengeId>;
    readonly take: (id: SignIn.ChallengeId) => Effect.Effect<Option.Option<Challenge>>;
  }
>()("@seelater/backend-auth/PasskeyChallenges") {}

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  return PasskeyChallenges.of({
    put: (challenge) =>
      Effect.gen(function* () {
        const id = SignIn.ChallengeId.make(
          Base64Url.encode(crypto.getRandomValues(new Uint8Array(24))),
        );
        const now = yield* Clock.currentTimeMillis;
        const json = yield* Schema.encodeEffect(Json)(challenge);
        yield* db.batch([
          D1Database.sql`DELETE FROM passkey_challenges WHERE expires_at <= ${now}`,
          D1Database.sql`INSERT INTO passkey_challenges (id, challenge, expires_at)
            VALUES (${id}, ${json}, ${now + ttlSeconds * 1000})`,
        ]);
        return id;
      }).pipe(Effect.orDie),
    take: (id) =>
      Effect.gen(function* () {
        const [row] = yield* db.all(
          D1Database.sql`DELETE FROM passkey_challenges WHERE id = ${id}
            RETURNING challenge, expires_at`,
        );
        if (row === undefined) return Option.none();
        if (Number(row["expires_at"]) <= (yield* Clock.currentTimeMillis)) return Option.none();
        return Option.some(yield* Schema.decodeEffect(Json)(String(row["challenge"])));
      }).pipe(Effect.orDie),
  });
});

export const layer: Layer.Layer<PasskeyChallenges, never, D1Database.Database> =
  Layer.effect(PasskeyChallenges)(make);
