import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";

export type VisibilityState = "visible" | "hidden";

export class Visibility extends Context.Service<
  Visibility,
  {
    readonly current: Effect.Effect<VisibilityState>;
    readonly changes: Stream.Stream<VisibilityState>;
    readonly focused: Stream.Stream<void>;
  }
>()("@seelater/web-platform/Visibility") {}

export const layer: Layer.Layer<Visibility> = Layer.succeed(Visibility)({
  current: Effect.sync(() => document.visibilityState),
  changes: Stream.callback<VisibilityState>((queue) => {
    const emit = () => Queue.offerUnsafe(queue, document.visibilityState);
    return Effect.acquireRelease(
      Effect.sync(() => {
        document.addEventListener("visibilitychange", emit);
        emit();
      }),
      () => Effect.sync(() => document.removeEventListener("visibilitychange", emit)),
    );
  }).pipe(Stream.changes),
  focused: Stream.callback<void>((queue) => {
    const emit = () => Queue.offerUnsafe(queue, undefined);
    return Effect.acquireRelease(
      Effect.sync(() => window.addEventListener("focus", emit)),
      () => Effect.sync(() => window.removeEventListener("focus", emit)),
    );
  }),
});
