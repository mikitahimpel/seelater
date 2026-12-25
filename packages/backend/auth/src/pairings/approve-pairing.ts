import * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Pairing from "@seelater/contracts-domain/pairing";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Redacted from "effect/Redacted";
import * as ApiTokenSecret from "../api-tokens/api-token-secret.ts";
import * as PairingsRepo from "./pairings-repo.ts";

export const hashCode = (code: Pairing.PairingCode) => ApiTokenSecret.hash(Redacted.make(code));

export const approvePairing = Effect.fn("approvePairing")(function* (
  code: Pairing.PairingCode,
  name: string,
  kind: Device.ExtensionKind = "zen",
) {
  const pairings = yield* PairingsRepo.PairingsRepo;
  const now = yield* DateTime.now;
  const device: Device.Device = {
    id: Device.DeviceId.make(crypto.randomUUID()),
    name,
    kind,
    mode: "view",
    createdAt: now,
  };
  const approved = yield* pairings.approve({
    codeHash: yield* hashCode(code),
    device,
    expiresAt: DateTime.add(now, { minutes: Pairing.pairingTtlMinutes }),
  });
  if (!approved)
    return yield* new Errors.Conflict({ message: "This pairing code was already approved" });
  return device;
});
