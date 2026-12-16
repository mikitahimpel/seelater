import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Security from "@seelater/contracts-api/security";
import type * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const dayOf = (at: DateTime.Utc): string => DateTime.formatIso(at).slice(0, 10);

export const nextDay = (at: DateTime.Utc): DateTime.Utc =>
  DateTime.add(DateTime.startOf(at, "day"), { days: 1 });

export interface Usage {
  readonly dailyQuota: User.DailyAiQuota;
  readonly usedToday: number;
}

export const remaining = (usage: Usage): number =>
  usage.dailyQuota === null ? Infinity : Math.max(usage.dailyQuota - usage.usedToday, 0);

export class AiQuota extends Context.Service<
  AiQuota,
  {
    readonly reserve: Effect.Effect<boolean, D1Database.DatabaseError, Security.CurrentUser>;
    readonly release: Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly usage: Effect.Effect<Usage, D1Database.DatabaseError, Security.CurrentUser>;
  }
>()("@seelater/backend-users/AiQuota") {}

const UsageRow = Schema.Struct({
  dailyQuota: Schema.NullOr(Schema.Int),
  usedToday: Schema.Int,
});

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);
  const today = Effect.map(DateTime.now, dayOf);
  return AiQuota.of({
    reserve: Effect.gen(function* () {
      const user = yield* Security.CurrentUser;
      const day = yield* today;
      const counted = yield* db.first(
        D1Database.sql`INSERT INTO ai_usage (user_id, day, links)
          SELECT u.id, ${day}, 1 FROM users u
          WHERE u.id = ${user.id} AND (u.daily_ai_quota IS NULL OR u.daily_ai_quota > 0)
          ON CONFLICT (user_id, day) DO UPDATE SET links = links + 1
          WHERE links < COALESCE(
            (SELECT daily_ai_quota FROM users WHERE id = excluded.user_id), links + 1)
          RETURNING links`,
      );
      return Option.isSome(counted);
    }),
    release: Effect.gen(function* () {
      const user = yield* Security.CurrentUser;
      const day = yield* today;
      yield* db.run(
        D1Database.sql`UPDATE ai_usage SET links = MAX(links - 1, 0)
          WHERE user_id = ${user.id} AND day = ${day}`,
      );
    }),
    usage: Effect.gen(function* () {
      const user = yield* Security.CurrentUser;
      const day = yield* today;
      const row = yield* D1Database.queryFirst(UsageRow)(
        D1Database.sql`SELECT u.daily_ai_quota AS dailyQuota,
            COALESCE((SELECT links FROM ai_usage a WHERE a.user_id = u.id AND a.day = ${day}), 0)
              AS usedToday
          FROM users u WHERE u.id = ${user.id}`,
      ).pipe(provide);
      return Option.getOrElse(row, (): Usage => ({ dailyQuota: 0, usedToday: 0 }));
    }),
  });
});

export const layer: Layer.Layer<AiQuota, never, D1Database.Database> = Layer.effect(AiQuota)(make);

export const layerUnlimited: Layer.Layer<AiQuota> = Layer.succeed(AiQuota)({
  reserve: Effect.succeed(true),
  release: Effect.void,
  usage: Effect.succeed({ dailyQuota: null, usedToday: 0 }),
});
