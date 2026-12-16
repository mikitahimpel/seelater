import { Schema } from "effect";
import * as Device from "./device.ts";
import * as Link from "./link.ts";
import * as Tab from "./tab.ts";
import * as Timestamp from "./timestamp.ts";

export const LinkUpdated = Schema.Struct({
  type: Schema.Literal("link.updated"),
  at: Timestamp.Timestamp,
  link: Link.Link,
}).annotate({ identifier: "LinkUpdated" });
export type LinkUpdated = typeof LinkUpdated.Type;

export const LinkDeleted = Schema.Struct({
  type: Schema.Literal("link.deleted"),
  at: Timestamp.Timestamp,
  id: Link.LinkId,
}).annotate({ identifier: "LinkDeleted" });
export type LinkDeleted = typeof LinkDeleted.Type;

export const TabsUpdated = Schema.Struct({
  type: Schema.Literal("tabs.updated"),
  at: Timestamp.Timestamp,
  device: Device.Device,
  snapshot: Tab.TabsSnapshot,
  saved: Schema.Array(Tab.SavedTab),
}).annotate({ identifier: "TabsUpdated" });
export type TabsUpdated = typeof TabsUpdated.Type;

export const DeviceUpdated = Schema.Struct({
  type: Schema.Literal("device.updated"),
  at: Timestamp.Timestamp,
  device: Device.Device,
}).annotate({ identifier: "DeviceUpdated" });
export type DeviceUpdated = typeof DeviceUpdated.Type;

export const StreamReady = Schema.Struct({
  type: Schema.Literal("stream.ready"),
  at: Timestamp.Timestamp,
}).annotate({ identifier: "StreamReady" });
export type StreamReady = typeof StreamReady.Type;

export const LinkEvent = Schema.Union([
  LinkUpdated,
  LinkDeleted,
  TabsUpdated,
  DeviceUpdated,
  StreamReady,
]).annotate({ identifier: "LinkEvent" });
export type LinkEvent = typeof LinkEvent.Type;

export const LinkEventFromJson = Schema.fromJsonString(LinkEvent);

export const ping = "ping";
export const pong = "pong";
