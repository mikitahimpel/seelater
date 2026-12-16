import { Schema } from "effect";
import * as Device from "./device.ts";
import * as Link from "./link.ts";
import * as Space from "./space.ts";
import * as Timestamp from "./timestamp.ts";

export const TabWindow = Schema.Struct({
  id: Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(200))),
  name: Schema.optionalKey(
    Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(200))),
  ),
}).annotate({ identifier: "TabWindow" });
export type TabWindow = typeof TabWindow.Type;

export const TabTopic = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(64)),
).annotate({ identifier: "TabTopic" });
export type TabTopic = typeof TabTopic.Type;

export const OpenTab = Schema.Struct({
  url: Link.Url,
  title: Schema.NullOr(Schema.String),
  openedAt: Schema.NullOr(Timestamp.Timestamp),
  lastSeenAt: Timestamp.Timestamp,
  lastActiveAt: Schema.optionalKey(Timestamp.Timestamp),
  window: Schema.optionalKey(TabWindow),
  space: Schema.optionalKey(Space.Space),
  faviconUrl: Schema.optionalKey(Link.Url),
  topic: Schema.optionalKey(TabTopic),
}).annotate({ identifier: "OpenTab" });
export type OpenTab = typeof OpenTab.Type;

export const TabsSnapshot = Schema.Struct({
  deviceId: Device.DeviceId,
  takenAt: Timestamp.Timestamp,
  tabs: Schema.Array(OpenTab),
}).annotate({ identifier: "TabsSnapshot" });
export type TabsSnapshot = typeof TabsSnapshot.Type;

export const SavedTab = Schema.Struct({
  url: Link.Url,
  linkId: Link.LinkId,
  imageUrl: Schema.NullOr(Link.Url),
}).annotate({ identifier: "SavedTab" });
export type SavedTab = typeof SavedTab.Type;
