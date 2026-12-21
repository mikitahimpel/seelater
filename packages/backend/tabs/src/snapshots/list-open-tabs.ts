import type * as TabsApi from "@seelater/contracts-api/tabs";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as DeviceSilence from "../devices/device-silence.ts";
import * as DevicesRepo from "../devices/devices-repo.ts";
import * as OpenTabsRepo from "./open-tabs-repo.ts";
import * as TabTopics from "./tab-topics.ts";
import * as SavedTabs from "./saved-tabs.ts";

export const listOpenTabs = Effect.gen(function* () {
  const at = yield* DateTime.now;
  const devices = yield* OpenTabsRepo.OpenTabsRepo.use((repo) => repo.listAll);
  const contacts = yield* DevicesRepo.DevicesRepo.use((repo) => repo.activity);
  const contactOf = new Map(contacts.map((contact) => [contact.deviceId as string, contact]));
  const saved = yield* SavedTabs.savedTabs(devices.flatMap((entry) => entry.snapshot?.tabs ?? []));
  const topics = yield* TabTopics.topicsFor(
    devices.flatMap((entry) => (entry.snapshot?.tabs ?? []).map((tab) => tab.url)),
  );
  const topicOf = new Map(topics.map((entry) => [entry.url as string, entry.topic]));
  const savedUrls = new Map(saved.map((tab) => [tab.url as string, tab]));
  return {
    devices: devices.map((entry): TabsApi.DeviceTabs => {
      const lastSeenAt = contactOf.get(entry.device.id)?.lastSeenAt ?? null;
      const silent = DeviceSilence.isSilent({
        kind: entry.device.kind,
        tabsTakenAt: entry.snapshot?.takenAt ?? null,
        lastSeenAt,
        now: at,
      });
      return {
        ...entry,
        snapshot:
          entry.snapshot === null
            ? null
            : {
                ...entry.snapshot,
                tabs: entry.snapshot.tabs.map((tab) => {
                  const topic = topicOf.get(tab.url);
                  return topic === undefined ? tab : { ...tab, topic };
                }),
              },
        lastSeenAt,
        silent,
        saved: (entry.snapshot?.tabs ?? []).flatMap((tab) => {
          const hit = savedUrls.get(tab.url);
          return hit === undefined ? [] : [hit];
        }),
      };
    }),
    at,
  };
}).pipe(Effect.withSpan("listOpenTabs"));
