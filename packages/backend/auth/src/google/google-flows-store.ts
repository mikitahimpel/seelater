import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Invite from "@seelater/contracts-domain/invite";
import * as User from "@seelater/contracts-domain/user";
import * as Clock from "effect/Clock";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const StoredGoogleFlow = Schema.Struct({
  verifier: Schema.String,
  nonce: Schema.String,
  bindingHash: Schema.String,
  redirect: Schema.String,
  invite: Schema.optionalKey(Invite.InviteToken),
  linkUserId: Schema.optionalKey(User.UserId),
  appChallenge: Schema.optionalKey(Schema.String),
});
export type StoredGoogleFlow = typeof StoredGoogleFlow.Type;

const Json = Schema.fromJsonString(StoredGoogleFlow);

export const ttlSeconds = 600;

export class GoogleFlowsStore extends Context.Service<
  GoogleFlowsStore,
  {
    readonly put: (state: string, flow: StoredGoogleFlow) => Effect.Effect<void>;
    readonly take: (state: string) => Effect.Effect<Option.Option<StoredGoogleFlow>>;
  }
>()("@seelater/backend-auth/GoogleFlowsStore") {}

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  return GoogleFlowsStore.of({
    put: (state, flow) =>
      Effect.gen(function* () {
        const now = yield* Clock.currentTimeMillis;
        const json = yield* Schema.encodeEffect(Json)(flow);
        yield* db.batch([
          D1Database.sql`DELETE FROM google_flows WHERE expires_at <= ${now}`,
          D1Database.sql`INSERT INTO google_flows (state, flow, expires_at)
            VALUES (${state}, ${json}, ${now + ttlSeconds * 1000})`,
        ]);
      }).pipe(Effect.orDie),
    take: (state) =>
      Effect.gen(function* () {
        if (!/^[A-Za-z0-9_-]{20,100}$/.test(state)) return Option.none();
        const [row] = yield* db.all(
          D1Database.sql`DELETE FROM google_flows WHERE state = ${state} RETURNING flow, expires_at`,
        );
        if (row === undefined) return Option.none();
        if (Number(row["expires_at"]) <= (yield* Clock.currentTimeMillis)) return Option.none();
        return Option.some(yield* Schema.decodeEffect(Json)(String(row["flow"])));
      }).pipe(Effect.orDie),
  });
});

export const layer: Layer.Layer<GoogleFlowsStore, never, D1Database.Database> =
  Layer.effect(GoogleFlowsStore)(make);
