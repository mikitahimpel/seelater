import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";

export const randomSecret = () => Base64Url.encode(crypto.getRandomValues(new Uint8Array(32)));

export const challengeOf = (verifier: string): Effect.Effect<string> =>
  Effect.promise(() => crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))).pipe(
    Effect.map((digest) => Base64Url.encode(new Uint8Array(digest))),
  );
