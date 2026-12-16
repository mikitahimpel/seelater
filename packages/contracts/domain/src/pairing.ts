import { Schema } from "effect";

export const PairingCode = Schema.String.pipe(
  Schema.check(
    Schema.isPattern(/^[A-Za-z0-9_-]{32,128}$/, {
      message: "Expected a base64url pairing code of 32 to 128 characters",
    }),
  ),
  Schema.brand("PairingCode"),
).annotate({ identifier: "PairingCode" });
export type PairingCode = typeof PairingCode.Type;

export const pairingTtlMinutes = 10;
