import * as Kv from "@seelater/backend-platform/kv";
import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Clock from "effect/Clock";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";

export interface Options {
  readonly limit: number;
  readonly windowSeconds: number;
}

export const defaultOptions: Options = { limit: 120, windowSeconds: 60 };

const minimumTtlSeconds = 60;

export class SaveRateLimiter extends Context.Service<
  SaveRateLimiter,
  {
    readonly consume: Effect.Effect<void, Errors.RateLimited | Kv.KvError, Security.CurrentUser>;
  }
>()("@seelater/backend-links/SaveRateLimiter") {}

export const make = (options: Options) =>
  Effect.gen(function* () {
    const kv = yield* Kv.Kv;
    const windowMillis = options.windowSeconds * 1000;
    return SaveRateLimiter.of({
      consume: Effect.gen(function* () {
        const user = yield* Security.CurrentUser;
        const now = yield* Clock.currentTimeMillis;
        const windowStart = Math.floor(now / windowMillis) * windowMillis;
        const key = `rate-limit:save:user:${user.id}:${windowStart}`;
        const used = Option.match(yield* kv.get(key), {
          onNone: () => 0,
          onSome: (value) => Number.parseInt(value, 10) || 0,
        });
        if (used >= options.limit) {
          return yield* new Errors.RateLimited({
            retryAfterSeconds: Math.ceil((windowStart + windowMillis - now) / 1000),
          });
        }
        yield* kv.put(key, String(used + 1), {
          expirationTtl: Math.max(options.windowSeconds, minimumTtlSeconds),
        });
      }).pipe(Effect.withSpan("SaveRateLimiter.consume")),
    });
  });

export const layer = (
  options: Options = defaultOptions,
): Layer.Layer<SaveRateLimiter, never, Kv.Kv> => Layer.effect(SaveRateLimiter)(make(options));
