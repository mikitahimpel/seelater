import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { tryCall, type BrowserError } from "./browser-error.ts";

export class ExtensionPages extends Context.Service<
  ExtensionPages,
  {
    readonly openOptions: Effect.Effect<void, BrowserError>;
    readonly closeCurrent: Effect.Effect<void>;
    readonly installed: Stream.Stream<void>;
  }
>()("@seelater/ext-platform/ExtensionPages") {}

export const layer: Layer.Layer<ExtensionPages> = Layer.succeed(ExtensionPages)({
  openOptions: tryCall("runtime.openOptionsPage", () => browser.runtime.openOptionsPage()),
  closeCurrent: Effect.sync(() => window.close()),
  installed: Stream.callback<void>((queue) => {
    const listener = (details: browser.runtime._OnInstalledDetails) => {
      if (details.reason === "install") Queue.offerUnsafe(queue, undefined);
    };
    return Effect.acquireRelease(
      Effect.sync(() => browser.runtime.onInstalled.addListener(listener)),
      () => Effect.sync(() => browser.runtime.onInstalled.removeListener(listener)),
    );
  }),
});
