import * as SaveAllAndClose from "@seelater/ext-capture/save-all-and-close";
import * as SaveCurrentTab from "@seelater/ext-capture/save-current-tab";
import * as CommandsPoller from "@seelater/ext-device-commands/commands-poller";
import * as ExtensionPages from "@seelater/ext-platform/extension-pages";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as Live from "@seelater/ext-platform/live";
import * as TabSync from "@seelater/ext-tab-sync/tab-sync";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Stream from "effect/Stream";
import { defineBackground } from "wxt/utils/define-background";

export const saveAllConfirmPage = "/save-all-and-close.html";

export const firstRun: Layer.Layer<never, never, ExtensionPages.ExtensionPages> =
  Layer.effectDiscard(
    Effect.gen(function* () {
      const pages = yield* ExtensionPages.ExtensionPages;
      yield* Effect.forkScoped(
        Stream.runForEach(pages.installed, () => Effect.ignore(pages.openOptions, { log: "Warn" })),
        { startImmediately: true },
      );
    }),
  );

export const layer: Layer.Layer<never, never, Live.Services> = Layer.mergeAll(
  SaveCurrentTab.layer,
  SaveAllAndClose.layer({ confirmPage: saveAllConfirmPage }),
  CommandsPoller.layer,
  TabSync.layer(),
  firstRun,
);

export const safariLayer: Layer.Layer<never, never, Live.Services> = TabSync.layer();

export const main = (
  platform: Layer.Layer<Live.Services>,
  features: Layer.Layer<never, never, Live.Services> = layer,
): Effect.Effect<never> => Layer.launch(features.pipe(Layer.provide(platform)));

export default defineBackground({
  persistent: { safari: false },
  main: () => {
    if (import.meta.env.BROWSER === "safari") {
      Tabs.wakeOnTabChanges();
      Effect.runFork(main(Live.layerSafari, safariLayer));
      return;
    }
    Effect.runFork(main(Live.layer));
  },
});
