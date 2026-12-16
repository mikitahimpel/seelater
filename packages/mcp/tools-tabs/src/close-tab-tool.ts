import * as Command from "@seelater/contracts-domain/command";
import * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Link from "@seelater/contracts-domain/link";
import * as ApiClient from "@seelater/mcp-platform/api-client";
import { Effect, Schema } from "effect";
import { Tool } from "effect/ai";

export const tool = Tool.make("close_tab_on_device", {
  description:
    "Close every tab with this URL on a device, without saving it. Use archive_tab to keep it. " +
    "The device closes the tab the next time it checks for commands. Only a device whose mode " +
    "is control (see list_open_tabs) takes commands: a view-only one answers Conflict, and " +
    "SeeLater changes nothing in it; only its user can switch it, in Settings.",
  parameters: Schema.Struct({
    deviceId: Device.DeviceId.annotate({ description: "The device the tab is open on." }),
    url: Link.Url.annotate({ description: "The tab's URL, as listed by list_open_tabs." }),
  }),
  success: Command.Command,
  failure: Schema.Union([Errors.NotFound, Errors.Conflict]),
})
  .annotate(Tool.Destructive, true)
  .annotate(Tool.OpenWorld, false);

const defects = { HttpClientError: Effect.die, SchemaError: Effect.die, Unauthorized: Effect.die };

export const handler = Effect.gen(function* () {
  const client = yield* ApiClient.SeeLaterApiClient;
  return Effect.fn("close_tab_on_device")(function* (params: Tool.Parameters<typeof tool>) {
    return yield* client.devices
      .sendCommand({
        params: { id: params.deviceId },
        payload: { kind: "close-tab", url: params.url },
      })
      .pipe(Effect.catchTags(defects));
  });
});
