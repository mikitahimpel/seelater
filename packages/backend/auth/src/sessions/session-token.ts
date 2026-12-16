import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";
import * as Redacted from "effect/Redacted";
import * as ApiTokenSecret from "../api-tokens/api-token-secret.ts";

export const generate: Effect.Effect<Redacted.Redacted<string>> = Effect.sync(() =>
  Redacted.make(
    Base64Url.encode(crypto.getRandomValues(new Uint8Array(ApiTokenSecret.randomBytes))),
  ),
);

export const hash = ApiTokenSecret.hash;
