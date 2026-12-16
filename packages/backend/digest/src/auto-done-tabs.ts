import * as SaveLinksBatch from "@seelater/backend-links/save-links-batch";
import * as UpdateLink from "@seelater/backend-links/update-link";
import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as CommandsRepo from "@seelater/backend-tabs/commands-repo";
import * as DeviceSilence from "@seelater/backend-tabs/device-silence";
import * as DevicesRepo from "@seelater/backend-tabs/devices-repo";
import * as EnqueueCommand from "@seelater/backend-tabs/enqueue-command";
import * as OpenTabsRepo from "@seelater/backend-tabs/open-tabs-repo";
import type * as Tab from "@seelater/contracts-domain/tab";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";

const openedAt = (tab: Tab.OpenTab): DateTime.Utc => tab.openedAt ?? tab.lastSeenAt;

export const autoDoneTabs = Effect.fn("autoDoneTabs")(function* () {
  const config = yield* SeeLaterConfig.SeeLaterConfig;
  const openTabs = yield* OpenTabsRepo.OpenTabsRepo;
  const commands = yield* CommandsRepo.CommandsRepo;
  const now = yield* DateTime.now;
  const cutoff = DateTime.subtract(now, { days: config.archiveAfterDays });
  const contacts = yield* DevicesRepo.DevicesRepo.use((repo) => repo.activity);
  const lastSeenAt = new Map(contacts.map((contact) => [contact.deviceId, contact.lastSeenAt]));

  let closed = 0;
  for (const { device, snapshot } of yield* openTabs.listAll) {
    if (!EnqueueCommand.takesCommands(device)) continue;
    if (snapshot === null) continue;
    const silent = DeviceSilence.isSilent({
      kind: device.kind,
      tabsTakenAt: snapshot.takenAt,
      lastSeenAt: lastSeenAt.get(device.id) ?? null,
      now,
    });
    if (silent) continue;
    const closing = new Set(
      (yield* commands.listByDevice(device.id, "pending")).flatMap((command) =>
        command.payload.kind === "close-tab" ? [command.payload.url] : [],
      ),
    );
    const stale = new Map<string, Tab.OpenTab>();
    for (const tab of snapshot.tabs) {
      if (DateTime.isLessThan(openedAt(tab), cutoff) && !closing.has(tab.url)) {
        if (!stale.has(tab.url)) stale.set(tab.url, tab);
      }
    }
    if (stale.size === 0) continue;

    const tabs = [...stale.values()];
    const saved = yield* SaveLinksBatch.saveLinks(
      { kind: "device", deviceId: device.id },
      tabs.map((tab) => ({
        url: tab.url,
        ...(tab.title === null ? {} : { title: tab.title }),
        ...(tab.space === undefined ? {} : { space: tab.space }),
      })),
    );
    for (const link of saved) {
      if (link.status === "new") {
        yield* UpdateLink.updateLink(link.id, { status: "done" }).pipe(
          Effect.catchTag("NotFound", () => Effect.void),
        );
      }
    }
    for (const tab of tabs) {
      yield* EnqueueCommand.enqueueIfControlled(device, { kind: "close-tab", url: tab.url });
    }
    closed += tabs.length;
  }
  yield* Effect.log(`auto-done: closed ${closed} tabs older than ${config.archiveAfterDays} days`);
  return closed;
});
