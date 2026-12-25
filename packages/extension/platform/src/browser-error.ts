import "./browser-global.ts";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";

export class BrowserError extends Data.TaggedError("BrowserError")<{
  readonly api: string;
  readonly cause?: unknown;
}> {}

export const tryCall = <A>(api: string, call: () => Promise<A>): Effect.Effect<A, BrowserError> =>
  Effect.tryPromise({ try: call, catch: (cause) => new BrowserError({ api, cause }) });
