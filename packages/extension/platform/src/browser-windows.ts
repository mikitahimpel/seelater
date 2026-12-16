import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import { tryCall, type BrowserError } from "./browser-error.ts";

export interface Window {
  readonly id: number;
  readonly focused: boolean;
  readonly incognito: boolean;
}

export class Windows extends Context.Service<
  Windows,
  {
    readonly list: Effect.Effect<ReadonlyArray<Window>, BrowserError>;
    readonly lastFocused: Effect.Effect<Option.Option<Window>, BrowserError>;
    readonly current: Effect.Effect<Option.Option<Window>, BrowserError>;
    readonly openPopup: (
      path: string,
      size: { readonly width: number; readonly height: number },
    ) => Effect.Effect<void, BrowserError>;
    readonly remove: (id: number) => Effect.Effect<void, BrowserError>;
  }
>()("@seelater/ext-platform/Windows") {}

const fromBrowser = (window: browser.windows.Window): Option.Option<Window> =>
  window.id === undefined || window.id === browser.windows.WINDOW_ID_NONE
    ? Option.none()
    : Option.some({ id: window.id, focused: window.focused, incognito: window.incognito });

export const layer: Layer.Layer<Windows> = Layer.succeed(Windows)({
  list: Effect.map(
    tryCall("windows.getAll", () => browser.windows.getAll({ windowTypes: ["normal"] })),
    (windows) => windows.flatMap((window) => Option.toArray(fromBrowser(window))),
  ),
  lastFocused: Effect.map(
    tryCall("windows.getLastFocused", () =>
      browser.windows.getLastFocused({ windowTypes: ["normal"] }),
    ),
    fromBrowser,
  ),
  current: Effect.map(
    tryCall("windows.getCurrent", () => browser.windows.getCurrent()),
    fromBrowser,
  ),
  openPopup: (path, size) =>
    Effect.asVoid(
      tryCall("windows.create", () =>
        browser.windows.create({
          type: "popup",
          url: browser.runtime.getURL(path),
          width: size.width,
          height: size.height,
        }),
      ),
    ),
  remove: (id) => tryCall("windows.remove", () => browser.windows.remove(id)),
});
