import * as Effect from "effect/Effect";
import * as Hex from "effect/encoding/Hex";

export const hash = (secret: string): Effect.Effect<string> =>
  Effect.promise(() => crypto.subtle.digest("SHA-256", new TextEncoder().encode(secret))).pipe(
    Effect.map((digest) => Hex.encode(new Uint8Array(digest))),
  );
