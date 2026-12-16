import type * as Device from "@seelater/contracts-domain/device";
import * as Effect from "effect/Effect";
import * as DevicesRepo from "./devices-repo.ts";

export const devicesActivity = DevicesRepo.DevicesRepo.use((repo) => repo.activity).pipe(
  Effect.map((contacts) =>
    contacts.map((contact): Device.DeviceActivity => ({
      deviceId: contact.deviceId,
      lastSeenAt: contact.lastSeenAt,
      lastSave: contact.lastSave,
    })),
  ),
  Effect.withSpan("devicesActivity"),
);
