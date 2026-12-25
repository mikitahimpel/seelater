import { Schema } from "effect";
import * as Timestamp from "./timestamp.ts";

export const DeviceId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("DeviceId"),
).annotate({ identifier: "DeviceId" });
export type DeviceId = typeof DeviceId.Type;

export const DeviceKind = Schema.Literals(["zen", "chromium", "ios", "mac-agent"]).annotate({
  identifier: "DeviceKind",
});
export type DeviceKind = typeof DeviceKind.Type;

export const ExtensionKind = Schema.Literals(["zen", "chromium"]).annotate({
  identifier: "ExtensionKind",
});
export type ExtensionKind = typeof ExtensionKind.Type;

export const isBrowserExtension = (kind: DeviceKind): kind is ExtensionKind =>
  kind === "zen" || kind === "chromium";

export const ExtensionBrowser = Schema.Literals(["zen", "chrome", "edge", "brave"]).annotate({
  identifier: "ExtensionBrowser",
});
export type ExtensionBrowser = typeof ExtensionBrowser.Type;

export const kindOfBrowser = (browser: ExtensionBrowser): ExtensionKind =>
  browser === "zen" ? "zen" : "chromium";

export const browserNames: Readonly<Record<ExtensionBrowser, string>> = {
  zen: "Zen",
  chrome: "Chrome",
  edge: "Edge",
  brave: "Brave",
};

export const DeviceName = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(100), Schema.isTrimmed()),
).annotate({ identifier: "DeviceName" });

export const DeviceMode = Schema.Literals(["view", "control"]).annotate({
  identifier: "DeviceMode",
});
export type DeviceMode = typeof DeviceMode.Type;

export const Device = Schema.Struct({
  id: DeviceId,
  name: DeviceName,
  kind: DeviceKind,
  mode: DeviceMode,
  createdAt: Timestamp.Timestamp,
}).annotate({ identifier: "Device" });
export type Device = typeof Device.Type;

export const DeviceLastSave = Schema.Struct({
  at: Timestamp.Timestamp,
  linkId: Schema.String.pipe(Schema.check(Schema.isNonEmpty())),
  url: Schema.String,
  title: Schema.NullOr(Schema.String),
}).annotate({ identifier: "DeviceLastSave" });
export type DeviceLastSave = typeof DeviceLastSave.Type;

export const DeviceActivity = Schema.Struct({
  deviceId: DeviceId,
  lastSeenAt: Schema.NullOr(Timestamp.Timestamp),
  lastSave: Schema.NullOr(DeviceLastSave),
}).annotate({ identifier: "DeviceActivity" });
export type DeviceActivity = typeof DeviceActivity.Type;
