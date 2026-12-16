import * as SaveLink from "@seelater/backend-links/save-link";
import * as UpdateLink from "@seelater/backend-links/update-link";
import type * as TabsApi from "@seelater/contracts-api/tabs";
import type * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as EnqueueCommand from "./commands/enqueue-command.ts";
import * as FindDevice from "./devices/find-device.ts";

export const archiveTab = Effect.fn("archiveTab")(function* (
  principal: Security.Principal,
  input: TabsApi.ArchiveTab,
) {
  const device = yield* FindDevice.findDevice(input.deviceId);
  const { created: _, ...saved } = yield* SaveLink.saveLink(principal, {
    url: input.url,
    ...(input.title === undefined ? {} : { title: input.title }),
    ...(input.space === undefined ? {} : { space: input.space }),
  });
  const link =
    saved.status === "new" ? yield* UpdateLink.updateLink(saved.id, { status: "done" }) : saved;
  const command = yield* EnqueueCommand.enqueueIfControlled(device, {
    kind: "close-tab",
    url: input.url,
  });
  return { link, command } satisfies TabsApi.ArchivedTab;
});
