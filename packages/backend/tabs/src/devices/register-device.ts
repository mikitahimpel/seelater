import type * as DevicesApi from "@seelater/contracts-api/devices";
import * as Device from "@seelater/contracts-domain/device";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as DevicesRepo from "./devices-repo.ts";

export const registerDevice = Effect.fn("registerDevice")(function* (
  input: DevicesApi.RegisterDevice,
) {
  const repo = yield* DevicesRepo.DevicesRepo;
  const device: Device.Device = {
    id: Device.DeviceId.make(crypto.randomUUID()),
    name: input.name,
    kind: input.kind,
    mode: "view",
    createdAt: yield* DateTime.now,
  };
  yield* repo.insert(device);
  return device;
});
