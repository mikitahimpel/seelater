import type * as Security from "@seelater/contracts-api/security";
import type * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as DevicesRepo from "./devices/devices-repo.ts";

const forbidden = (message: string) => new Errors.Forbidden({ message });

export const authorizeTabsWrite = Effect.fn("authorizeTabsWrite")(function* (
  principal: Security.Principal,
  target: Device.Device,
) {
  if (principal.kind === "user" || principal.deviceId === target.id) return;
  if (target.kind === "ios") {
    const repo = yield* DevicesRepo.DevicesRepo;
    const own = yield* repo.findById(principal.deviceId);
    if (Option.isSome(own) && own.value.kind === "mac-agent") return;
  }
  return yield* forbidden("A device may only report its own tabs");
});

export const authorizeCommandsAccess = (
  principal: Security.Principal,
  deviceId: Device.DeviceId,
): Effect.Effect<void, Errors.Forbidden> =>
  principal.kind === "user" || principal.deviceId === deviceId
    ? Effect.void
    : Effect.fail(forbidden("A device may only read its own commands"));

export const authorizeDeviceUpdate = (
  principal: Security.Principal,
  deviceId: Device.DeviceId,
): Effect.Effect<void, Errors.Forbidden> =>
  principal.kind === "user" || principal.deviceId === deviceId
    ? Effect.void
    : Effect.fail(forbidden("A device may only change itself"));
