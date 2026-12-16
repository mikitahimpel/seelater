import * as Kv from "@seelater/backend-platform/kv";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Clock from "effect/Clock";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";

export type Action = "passkey" | "passkey-sign-up" | "google" | "google-exchange";

export interface Options {
  readonly limit: number;
  readonly windowSeconds: number;
}

export const defaultOptions: Options = { limit: 30, windowSeconds: 60 };

const minimumTtlSeconds = 60;

export class SignInRateLimiter extends Context.Service<
  SignInRateLimiter,
  {
    readonly consume: (action: Action, ip: string) => Effect.Effect<void, Errors.RateLimited>;
  }
>()("@seelater/backend-auth/SignInRateLimiter") {}

export const make = (options: Options) =>
  Effect.gen(function* () {
    const kv = yield* Kv.Kv;
    const windowMillis = options.windowSeconds * 1000;
    return SignInRateLimiter.of({
      consume: Effect.fn("SignInRateLimiter.consume")(function* (action, ip) {
        const now = yield* Clock.currentTimeMillis;
        const windowStart = Math.floor(now / windowMillis) * windowMillis;
        const key = `rate-limit:sign-in:${action}:${ip}:${windowStart}`;
        const stored = yield* kv.get(key).pipe(Effect.orDie);
        const used = Option.match(stored, {
          onNone: () => 0,
          onSome: (value) => Number.parseInt(value, 10) || 0,
        });
        if (used >= options.limit) {
          return yield* new Errors.RateLimited({
            retryAfterSeconds: Math.ceil((windowStart + windowMillis - now) / 1000),
          });
        }
        yield* kv
          .put(key, String(used + 1), {
            expirationTtl: Math.max(options.windowSeconds, minimumTtlSeconds),
          })
          .pipe(Effect.orDie);
      }),
    });
  });

export const layer = (
  options: Options = defaultOptions,
): Layer.Layer<SignInRateLimiter, never, Kv.Kv> => Layer.effect(SignInRateLimiter)(make(options));
