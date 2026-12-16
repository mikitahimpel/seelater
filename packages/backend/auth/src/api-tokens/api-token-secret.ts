import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";
import * as Hex from "effect/encoding/Hex";
import * as Redacted from "effect/Redacted";

export const prefix = "stash_";

export const randomBytes = 32;

export const generate: Effect.Effect<Redacted.Redacted<string>> = Effect.sync(() =>
  Redacted.make(prefix + Base64Url.encode(crypto.getRandomValues(new Uint8Array(randomBytes)))),
);

export const hash = (token: Redacted.Redacted<string>): Effect.Effect<string> =>
  Effect.promise(() =>
    crypto.subtle.digest("SHA-256", new TextEncoder().encode(Redacted.value(token))),
  ).pipe(Effect.map((digest) => Hex.encode(new Uint8Array(digest))));

export const constantTimeEqual = (a: string, b: string): boolean => {
  const length = Math.max(a.length, b.length);
  let diff = a.length ^ b.length;
  for (let i = 0; i < length; i++) diff |= (a.charCodeAt(i) || 0) ^ (b.charCodeAt(i) || 0);
  return diff === 0;
};
