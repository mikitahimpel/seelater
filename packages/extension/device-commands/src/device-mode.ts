import * as Device from "@seelater/contracts-domain/device";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export const storageKey = "stash/device-mode";

export class NotADeviceError extends Data.TaggedError("NotADeviceError")<{}> {}

const decodeMode = Schema.decodeUnknownOption(Device.DeviceMode);

export const currentDevice = Effect.gen(function* () {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const principal = yield* client.auth.me();
  if (principal.kind !== "device") return yield* new NotADeviceError();
  return principal.deviceId;
});

export const stored: Effect.Effect<Device.DeviceMode, never, Storage.Storage> = Effect.flatMap(
  Storage.Storage,
  (storage) => storage.get(storageKey),
).pipe(
  Effect.map((value) => Option.getOrElse(Option.flatMap(value, decodeMode), () => "view" as const)),
  Effect.orElseSucceed(() => "view" as const),
);

const keep = (mode: Device.DeviceMode) =>
  Effect.flatMap(Storage.Storage, (storage) => storage.set(storageKey, mode)).pipe(
    Effect.ignore({ log: "Warn", message: "keeping the device mode failed" }),
    Effect.as(mode),
  );

export const refresh = Effect.fnUntraced(function* (deviceId: Device.DeviceId) {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const devices = yield* client.devices.list();
  const mode = devices.find((device) => device.id === deviceId)?.mode ?? "view";
  return yield* keep(mode);
});

export const set = Effect.fnUntraced(function* (mode: Device.DeviceMode) {
  const deviceId = yield* currentDevice;
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const device = yield* client.devices.update({ params: { id: deviceId }, payload: { mode } });
  return yield* keep(device.mode);
});
