import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { tryCall, type BrowserError } from "./browser-error.ts";

export interface Badge {
  readonly text: string;
  readonly color: string;
  readonly title: string | null;
}

export class ToolbarAction extends Context.Service<
  ToolbarAction,
  {
    readonly setBadge: (badge: Badge | null) => Effect.Effect<void, BrowserError>;
    readonly clicked: Stream.Stream<void>;
  }
>()("@seelater/ext-platform/ToolbarAction") {}

const api = () => browser.action ?? browser.browserAction;

export const layer: Layer.Layer<ToolbarAction> = Layer.succeed(ToolbarAction)({
  setBadge: (badge) =>
    Effect.all(
      [
        tryCall("action.setBadgeText", () => api().setBadgeText({ text: badge?.text ?? "" })),
        ...(badge === null
          ? []
          : [
              tryCall("action.setBadgeBackgroundColor", () =>
                api().setBadgeBackgroundColor({ color: badge.color }),
              ),
            ]),
        tryCall("action.setTitle", () => api().setTitle({ title: badge?.title ?? null })),
      ],
      { discard: true },
    ),
  clicked: Stream.callback<void>((queue) => {
    const listener = () => Queue.offerUnsafe(queue, undefined);
    return Effect.acquireRelease(
      Effect.sync(() => api().onClicked.addListener(listener)),
      () => Effect.sync(() => api().onClicked.removeListener(listener)),
    );
  }),
});
