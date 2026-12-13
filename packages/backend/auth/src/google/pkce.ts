import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";

// PKCE (RFC 7636) with S256, for both sides it plays here: the api as Google's client, and the
// iPhone app as the api's.

/** A fresh secret: 32 random bytes, base64url, 43 characters. */
export const randomSecret = () => Base64Url.encode(crypto.getRandomValues(new Uint8Array(32)));

/** The S256 challenge of a verifier: base64url of its SHA-256, without padding. */
export const challengeOf = (verifier: string): Effect.Effect<string> =>
  Effect.promise(() => crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))).pipe(
    Effect.map((digest) => Base64Url.encode(new Uint8Array(digest))),
  );
