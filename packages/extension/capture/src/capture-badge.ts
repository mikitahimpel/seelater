import * as ToolbarAction from "@seelater/ext-platform/browser-action";
import * as Effect from "effect/Effect";
import * as FiberHandle from "effect/FiberHandle";
import type * as Scope from "effect/Scope";

export const visibleSeconds = 4;

export type State =
  | { readonly _tag: "Saving" }
  | { readonly _tag: "Saved" }
  | { readonly _tag: "RateLimited"; readonly retryInSeconds: number }
  | { readonly _tag: "Offline"; readonly retryInSeconds: number }
  | { readonly _tag: "NeedsSetup" }
  | { readonly _tag: "Unsupported" }
  | { readonly _tag: "Failed" };

const green = "#2e7d32";
const amber = "#f9a825";
const red = "#c62828";
const grey = "#616161";

export const badge = (state: State): ToolbarAction.Badge => {
  switch (state._tag) {
    case "Saving":
      return { text: "…", color: grey, title: "Saving to SeeLater…" };
    case "Saved":
      return { text: "✓", color: green, title: "Saved to SeeLater" };
    case "RateLimited":
      return {
        text: "wait",
        color: amber,
        title: `SeeLater is rate limiting saves. Queued, retrying in ${state.retryInSeconds} s.`,
      };
    case "Offline":
      return {
        text: "off",
        color: amber,
        title: `SeeLater is unreachable. Queued, retrying in ${state.retryInSeconds} s.`,
      };
    case "NeedsSetup":
      return {
        text: "!",
        color: red,
        title: "Queued. Connect this browser in the SeeLater settings.",
      };
    case "Unsupported":
      return { text: "!", color: red, title: "Only http(s) pages can be saved to SeeLater." };
    case "Failed":
      return { text: "!", color: red, title: "SeeLater could not save this tab." };
  }
};

export interface CaptureBadge {
  readonly show: (state: State) => Effect.Effect<void>;
}

export const make: Effect.Effect<CaptureBadge, never, ToolbarAction.ToolbarAction | Scope.Scope> =
  Effect.gen(function* () {
    const action = yield* ToolbarAction.ToolbarAction;
    const handle = yield* FiberHandle.make<void, never>();
    const show = (state: State) =>
      Effect.asVoid(
        FiberHandle.run(
          handle,
          action
            .setBadge(badge(state))
            .pipe(
              Effect.andThen(
                state._tag === "Saving"
                  ? Effect.void
                  : Effect.andThen(
                      Effect.sleep(`${visibleSeconds} seconds`),
                      action.setBadge(null),
                    ),
              ),
              Effect.ignore({ log: "Warn" }),
            ),
        ),
      );
    return { show };
  });
