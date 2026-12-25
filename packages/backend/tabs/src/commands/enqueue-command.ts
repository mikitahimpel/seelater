import * as Command from "@seelater/contracts-domain/command";
import * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as FindDevice from "../devices/find-device.ts";
import * as CommandsRepo from "./commands-repo.ts";

export const pollsCommands = (device: Device.Device): boolean =>
  Device.isBrowserExtension(device.kind);

export const takesCommands = (device: Device.Device): boolean =>
  pollsCommands(device) && device.mode === "control";

export const viewOnly = (device: Device.Device): Errors.Conflict =>
  new Errors.Conflict({
    message: pollsCommands(device)
      ? `${device.name} is view only, so SeeLater changes nothing in its browser. ` +
        "To let it, choose Control browser in Settings → Devices & connections."
      : `${device.name} only reports its tabs, so SeeLater can't change anything in it.`,
  });

export const enqueueIfControlled = Effect.fn("enqueueIfControlled")(function* (
  device: Device.Device,
  payload: Command.CommandPayload,
) {
  if (!takesCommands(device)) return null;
  const repo = yield* CommandsRepo.CommandsRepo;
  const command: Command.Command = {
    id: Command.CommandId.make(crypto.randomUUID()),
    deviceId: device.id,
    payload,
    status: "pending",
    createdAt: yield* DateTime.now,
    completedAt: null,
  };
  yield* repo.insert(command);
  return command;
});

export const enqueueCommand = Effect.fn("enqueueCommand")(function* (
  deviceId: Device.DeviceId,
  payload: Command.CommandPayload,
) {
  const device = yield* FindDevice.findDevice(deviceId);
  const command = yield* enqueueIfControlled(device, payload);
  if (command === null) return yield* viewOnly(device);
  return command;
});
