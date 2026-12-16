import * as Clipboard from "@effect/platform-browser/Clipboard";
import type * as Devices from "@seelater/contracts-api/devices";
import type * as ApiToken from "@seelater/contracts-domain/api-token";
import type * as Device from "@seelater/contracts-domain/device";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as TabPatches from "@seelater/web-api-client/tab-patches";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Redacted from "effect/Redacted";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as SettingsRows from "./settings-rows.ts";

export const devices = ApiAtoms.query(["devices"], (client) => client.devices.list());

export const tokens = ApiAtoms.query(["tokens"], (client) => client.tokens.list());

export const reports = ApiAtoms.query(["tabs"], (client) => client.tabs.list());

export const rows = Atom.make((get) => {
  const all = get(reports);
  const modes = get(TabPatches.devices);
  const loaded = AsyncResult.isSuccess(all) ? all.value : undefined;
  const live =
    loaded === undefined ? undefined : TabPatches.apply(loaded, get(TabPatches.state)).devices;
  return AsyncResult.map(AsyncResult.all([get(devices), get(tokens)]), ([devices, tokens]) =>
    SettingsRows.make(SettingsRows.withLiveModes(devices, modes, loaded?.at), tokens, live),
  );
});

export const refresh = (registry: AtomRegistry.AtomRegistry): void => {
  registry.refresh(devices);
  registry.refresh(tokens);
  registry.refresh(reports);
};

export type IssueToken =
  | { readonly _tag: "NewDevice"; readonly device: Devices.RegisterDevice }
  | { readonly _tag: "ExistingDevice"; readonly deviceId: Device.DeviceId };

export const issueToken = ApiAtoms.mutation(["devices", "tokens"], (client, issue: IssueToken) =>
  Effect.flatMap(
    issue._tag === "NewDevice"
      ? Effect.map(client.devices.register({ payload: issue.device }), (device) => device.id)
      : Effect.succeed(issue.deviceId),
    (deviceId) => client.tokens.create({ payload: { deviceId } }),
  ),
);

export interface SetMode {
  readonly deviceId: Device.DeviceId;
  readonly mode: Device.DeviceMode;
}

export const setMode = ApiAtoms.mutation(["devices", "tabs"], (client, input: SetMode) =>
  client.devices.update({ params: { id: input.deviceId }, payload: { mode: input.mode } }),
);

export const removeDevice = ApiAtoms.mutation(
  ["devices", "tabs", "tokens"],
  (client, deviceId: Device.DeviceId) => client.devices.remove({ params: { id: deviceId } }),
);

export const revokeToken = ApiAtoms.mutation(["tokens"], (client, id: ApiToken.ApiTokenId) =>
  client.tokens.revoke({ params: { id } }),
);

export const clipboard: Atom.Writable<Layer.Layer<Clipboard.Clipboard>> = Atom.make(
  WebPlatform.layerClipboard,
).pipe(Atom.keepAlive);

const clipboardRuntime = Atom.runtime((get) => get(clipboard));

export const copyToken = clipboardRuntime.fn((token: Redacted.Redacted<string>) =>
  Effect.gen(function* () {
    const clipboard = yield* Clipboard.Clipboard;
    yield* clipboard.writeString(Redacted.value(token));
  }),
);
