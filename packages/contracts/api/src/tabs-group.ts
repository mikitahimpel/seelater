import * as Command from "@seelater/contracts-domain/command";
import * as Device from "@seelater/contracts-domain/device";
import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tab from "@seelater/contracts-domain/tab";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";
import * as Timestamp from "@seelater/contracts-domain/timestamp";

export const ReportTabs = Schema.Struct({
  takenAt: Timestamp.Timestamp,
  tabs: Schema.Array(Tab.OpenTab),
}).annotate({ identifier: "ReportTabs" });
export type ReportTabs = typeof ReportTabs.Type;

export const DeviceTabs = Schema.Struct({
  device: Device.Device,
  snapshot: Schema.NullOr(Tab.TabsSnapshot),
  saved: Schema.optionalKey(Schema.Array(Tab.SavedTab)),
  lastSeenAt: Schema.optionalKey(Schema.NullOr(Timestamp.Timestamp)),
  silent: Schema.optionalKey(Schema.Boolean),
}).annotate({ identifier: "DeviceTabs" });
export type DeviceTabs = typeof DeviceTabs.Type;

export const AllTabs = Schema.Struct({
  devices: Schema.Array(DeviceTabs),
  at: Schema.optionalKey(Timestamp.Timestamp),
}).annotate({ identifier: "AllTabs" });
export type AllTabs = typeof AllTabs.Type;

export const ArchiveTab = Schema.Struct({
  deviceId: Device.DeviceId,
  url: Link.Url,
  title: Schema.optionalKey(Link.LinkTitle),
  space: Schema.optionalKey(Space.Space),
}).annotate({ identifier: "ArchiveTab" });
export type ArchiveTab = typeof ArchiveTab.Type;

export const ArchivedTab = Schema.Struct({
  link: Link.Link,
  command: Schema.NullOr(Command.Command),
}).annotate({ identifier: "ArchivedTab" });
export type ArchivedTab = typeof ArchivedTab.Type;

export const maxTopicTabs = 100;

export const TopicRequest = Schema.Struct({
  urls: Schema.Array(Link.Url).pipe(Schema.check(Schema.isMaxLength(maxTopicTabs))),
}).annotate({ identifier: "TopicRequest" });
export type TopicRequest = typeof TopicRequest.Type;

export const TabTopicEntry = Schema.Struct({
  url: Link.Url,
  topic: Tab.TabTopic,
}).annotate({ identifier: "TabTopicEntry" });
export type TabTopicEntry = typeof TabTopicEntry.Type;

export const TabTopics = Schema.Struct({
  topics: Schema.Array(TabTopicEntry),
}).annotate({ identifier: "TabTopics" });
export type TabTopics = typeof TabTopics.Type;

export class TabsGroup extends HttpApiGroup.make("tabs")
  .add(
    HttpApiEndpoint.put("report", "/devices/:id/tabs", {
      params: { id: Device.DeviceId },
      payload: ReportTabs,
      success: HttpApiSchema.NoContent,
      error: [ErrorStatuses.NotFound, ErrorStatuses.Forbidden, ErrorStatuses.RateLimited],
    }),
    HttpApiEndpoint.get("list", "/tabs", {
      success: AllTabs,
    }),
    HttpApiEndpoint.post("topics", "/tabs/topics", {
      payload: TopicRequest,
      success: TabTopics,
    }),
    HttpApiEndpoint.post("archive", "/tabs/archive", {
      payload: ArchiveTab,
      success: ArchivedTab.pipe(HttpApiSchema.status(201)),
      error: [ErrorStatuses.NotFound, ErrorStatuses.RateLimited],
    }),
  )
  .middleware(Security.Authorization) {}
