import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as KeyValueStore from "effect/persistence/KeyValueStore";

export const keyPrefix = "seelater:dismissed:";

export class Dismissals extends Context.Service<
  Dismissals,
  {
    readonly isDismissed: (name: string) => Effect.Effect<boolean>;
    readonly dismiss: (name: string) => Effect.Effect<void>;
  }
>()("@seelater/web-platform/Dismissals") {}

export const make: Effect.Effect<Dismissals["Service"], never, KeyValueStore.KeyValueStore> =
  Effect.gen(function* () {
    const store = yield* KeyValueStore.KeyValueStore;
    return {
      isDismissed: (name) =>
        store.get(`${keyPrefix}${name}`).pipe(
          Effect.map((stored) => stored !== undefined),
          Effect.orElseSucceed(() => false),
        ),
      dismiss: (name) => store.set(`${keyPrefix}${name}`, "1").pipe(Effect.ignore),
    };
  });

export const layer: Layer.Layer<Dismissals, never, KeyValueStore.KeyValueStore> =
  Layer.effect(Dismissals)(make);
