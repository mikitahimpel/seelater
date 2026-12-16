import type * as TabsApi from "@seelater/contracts-api/tabs";
import * as Security from "@seelater/contracts-api/security";
import type * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import type * as Tab from "@seelater/contracts-domain/tab";
import * as LinkEvents from "@seelater/backend-platform/link-events";
import * as Clock from "effect/Clock";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as DeviceAccess from "../device-access.ts";
import * as FindDevice from "../devices/find-device.ts";
import * as OpenTabsRepo from "./open-tabs-repo.ts";
import * as SavedTabs from "./saved-tabs.ts";

export const reportLimit = { count: 60, windowMillis: 60_000 } as const;

const publish = (device: Device.Device, snapshot: Tab.TabsSnapshot) =>
  Effect.gen(function* () {
    const saved = yield* SavedTabs.savedTabs(snapshot.tabs);
    const user = yield* Security.CurrentUser;
    const events = yield* LinkEvents.LinkEvents;
    yield* events.publish(user.id, {
      type: "tabs.updated",
      at: yield* DateTime.now,
      device,
      snapshot,
      saved,
    });
  }).pipe(
    Effect.catchCause((cause) =>
      Effect.logWarning(`tabs events: ${device.id} was not published`, cause),
    ),
  );

export const replaceTabsSnapshot = Effect.fn("replaceTabsSnapshot")(function* (
  principal: Security.Principal,
  deviceId: Device.DeviceId,
  report: TabsApi.ReportTabs,
) {
  const device = yield* FindDevice.findDevice(deviceId);
  yield* DeviceAccess.authorizeTabsWrite(principal, device);
  const repo = yield* OpenTabsRepo.OpenTabsRepo;
  const now = yield* Clock.currentTimeMillis;
  const window = yield* repo.countReport(deviceId, now, reportLimit.windowMillis);
  if (window.count > reportLimit.count) {
    return yield* new Errors.RateLimited({
      retryAfterSeconds: Math.max(1, Math.ceil((window.endsAt - now) / 1000)),
    });
  }
  const snapshot = yield* repo.replace(deviceId, report.takenAt, report.tabs);
  yield* publish(device, snapshot);
});
