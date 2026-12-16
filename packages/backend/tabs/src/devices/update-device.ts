import type * as DevicesApi from "@seelater/contracts-api/devices";
import * as Security from "@seelater/contracts-api/security";
import type * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as LinkEvents from "@seelater/backend-platform/link-events";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as DeviceAccess from "../device-access.ts";
import * as DevicesRepo from "./devices-repo.ts";
import * as FindDevice from "./find-device.ts";

const publish = (device: Device.Device) =>
  Effect.gen(function* () {
    const user = yield* Security.CurrentUser;
    const events = yield* LinkEvents.LinkEvents;
    yield* events.publish(user.id, { type: "device.updated", at: yield* DateTime.now, device });
  }).pipe(
    Effect.catchCause((cause) =>
      Effect.logWarning(`device events: ${device.id} was not published`, cause),
    ),
  );

export const updateDevice = Effect.fn("updateDevice")(function* (
  principal: Security.Principal,
  id: Device.DeviceId,
  input: DevicesApi.UpdateDevice,
) {
  yield* FindDevice.findDevice(id);
  yield* DeviceAccess.authorizeDeviceUpdate(principal, id);
  const repo = yield* DevicesRepo.DevicesRepo;
  const updated = yield* repo.setMode(id, input.mode);
  const device = yield* Effect.fromOption(updated).pipe(
    Effect.mapError(() => new Errors.NotFound({ resource: "device", id })),
  );
  yield* publish(device);
  return device;
});
