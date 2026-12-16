import type * as Device from "@seelater/contracts-domain/device";
import * as DeviceMode from "@seelater/ext-device-commands/device-mode";
import * as OpenSeeLater from "@seelater/ext-popup/open-seelater";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import type * as Live from "@seelater/ext-platform/live";
import * as TabSync from "@seelater/ext-tab-sync/tab-sync";
import * as Effect from "effect/Effect";
import type * as ManagedRuntime from "effect/ManagedRuntime";
import * as OptionsView from "./options-view.ts";
import * as PairExtension from "./pair-extension.ts";
import * as SaveConfig from "./save-config.ts";

export type SyncResult =
  | { readonly _tag: "Synced" }
  | { readonly _tag: "Failed"; readonly message: string };

export type ModeResult =
  | { readonly _tag: "Set"; readonly mode: Device.DeviceMode }
  | { readonly _tag: "Failed"; readonly message: string };

export interface Actions {
  readonly load: () => Promise<OptionsView.View>;
  readonly connect: (
    webOrigin: string,
    onCheck: (check: string) => void,
    signal: AbortSignal,
  ) => Promise<PairExtension.Result>;
  readonly saveToken: (input: SaveConfig.Input) => Promise<SaveConfig.Result>;
  readonly openSeeLater: (webOrigin: string) => Promise<void>;
  readonly setMode: (mode: Device.DeviceMode) => Promise<ModeResult>;
  readonly syncTabs: () => Promise<SyncResult>;
  readonly disconnect: () => Promise<void>;
  readonly takeConnectRequest: () => Promise<boolean>;
}

const isAt = (origin: string) => (tab: Tabs.Tab) =>
  tab.url !== null && (tab.url === origin || tab.url.startsWith(`${origin}/`));

export const openSeeLater = (webOrigin: string) =>
  Effect.gen(function* () {
    const tabs = yield* Tabs.Tabs;
    const open = (yield* tabs.query()).find(isAt(webOrigin));
    yield* open === undefined ? tabs.open(`${webOrigin}/`) : tabs.focus(open.id);
  }).pipe(Effect.ignore({ log: "Warn" }));

export const syncTabs = TabSync.syncNow.pipe(
  Effect.as<SyncResult>({ _tag: "Synced" }),
  Effect.catchCause(() =>
    Effect.succeed<SyncResult>({
      _tag: "Failed",
      message: "Could not send the open tabs. SeeLater did not answer.",
    }),
  ),
);

export const setMode = (mode: Device.DeviceMode) =>
  DeviceMode.set(mode).pipe(
    Effect.map((set): ModeResult => ({ _tag: "Set", mode: set })),
    Effect.catchCause(() =>
      Effect.succeed<ModeResult>({
        _tag: "Failed",
        message: "Could not change it. SeeLater did not answer.",
      }),
    ),
  );

export const disconnect = Effect.flatMap(
  ExtensionConfig.ExtensionConfig,
  (config) => config.clear,
).pipe(Effect.ignore({ log: "Warn" }));

export const make = (
  runtime: ManagedRuntime.ManagedRuntime<Live.Services, never>,
  builtInOrigin: string,
): Actions => ({
  load: () => runtime.runPromise(OptionsView.load(builtInOrigin)),
  connect: (webOrigin, onCheck, signal) =>
    runtime.runPromise(PairExtension.connect(webOrigin, onCheck), { signal }),
  saveToken: (input) => runtime.runPromise(SaveConfig.submit(input)),
  openSeeLater: (webOrigin) => runtime.runPromise(openSeeLater(webOrigin)),
  setMode: (mode) => runtime.runPromise(setMode(mode)),
  syncTabs: () => runtime.runPromise(syncTabs),
  disconnect: () => runtime.runPromise(disconnect),
  takeConnectRequest: () => runtime.runPromise(OpenSeeLater.takeConnectRequest),
});
