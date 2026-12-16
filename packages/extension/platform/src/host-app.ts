import * as Context from "effect/Context";
import * as Layer from "effect/Layer";
import type * as Effect from "effect/Effect";
import { tryCall, type BrowserError } from "./browser-error.ts";

export const applicationId = "link.seelater.ios";

export class HostApp extends Context.Service<
  HostApp,
  {
    readonly request: (message: unknown) => Effect.Effect<unknown, BrowserError>;
  }
>()("@seelater/ext-platform/HostApp") {}

export const layer: Layer.Layer<HostApp> = Layer.succeed(HostApp)({
  request: (message) =>
    tryCall("runtime.sendNativeMessage", () =>
      browser.runtime.sendNativeMessage(applicationId, message),
    ),
});
