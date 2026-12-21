import * as Context from "effect/Context";
import type * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import { type BrowserError, tryCall } from "./browser-error.ts";

export class Clipboard extends Context.Service<
  Clipboard,
  {
    readonly write: (text: string) => Effect.Effect<void, BrowserError>;
  }
>()("@seelater/ext-platform/Clipboard") {}

export const layer: Layer.Layer<Clipboard> = Layer.succeed(Clipboard)({
  write: (text) => tryCall("clipboard.writeText", () => navigator.clipboard.writeText(text)),
});
