import * as Security from "@seelater/contracts-api/security";
import type * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as DevicesRepo from "./devices-repo.ts";

export const removeDevice = Effect.fn("removeDevice")(function* (id: Device.DeviceId) {
  const principal = yield* Security.CurrentPrincipal;
  if (principal.kind !== "user") {
    return yield* new Errors.Forbidden({ message: "Only the signed-in user may remove a device" });
  }
  const removed = yield* DevicesRepo.DevicesRepo.use((repo) => repo.remove(id));
  if (!removed) return yield* new Errors.NotFound({ resource: "device", id });
});
