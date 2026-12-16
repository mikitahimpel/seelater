import type * as Security from "@seelater/contracts-api/security";
import type * as Command from "@seelater/contracts-domain/command";
import type * as Device from "@seelater/contracts-domain/device";
import * as Effect from "effect/Effect";
import * as DeviceAccess from "../device-access.ts";
import * as FindDevice from "../devices/find-device.ts";
import * as CommandsRepo from "./commands-repo.ts";

export const listCommands = Effect.fn("listCommands")(function* (
  principal: Security.Principal,
  deviceId: Device.DeviceId,
  status?: Command.CommandStatus,
) {
  yield* FindDevice.findDevice(deviceId);
  yield* DeviceAccess.authorizeCommandsAccess(principal, deviceId);
  const repo = yield* CommandsRepo.CommandsRepo;
  return yield* repo.listByDevice(deviceId, status);
});
