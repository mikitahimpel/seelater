import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as KeyValueStore from "effect/persistence/KeyValueStore";

export const storageKey = "seelater:language";

export class Locale extends Context.Service<
  Locale,
  {
    /** The stored choice first, then the browser's languages, most wanted first. */
    readonly preferred: Effect.Effect<ReadonlyArray<string>>;
    readonly choose: (language: string) => Effect.Effect<void>;
    readonly apply: (language: string) => Effect.Effect<void>;
  }
>()("@seelater/web-platform/Locale") {}

export interface Host {
  readonly languages: Effect.Effect<ReadonlyArray<string>>;
  readonly apply: (language: string) => Effect.Effect<void>;
}

export const make = (
  host: Host,
): Effect.Effect<Locale["Service"], never, KeyValueStore.KeyValueStore> =>
  Effect.gen(function* () {
    const store = yield* KeyValueStore.KeyValueStore;
    const stored = store.get(storageKey).pipe(Effect.orElseSucceed(() => undefined));
    const preferred = Effect.gen(function* () {
      const choice = yield* stored;
      const languages = yield* host.languages;
      return choice === undefined ? languages : [choice, ...languages];
    });
    return {
      preferred,
      choose: (language) =>
        Effect.andThen(store.set(storageKey, language).pipe(Effect.ignore), host.apply(language)),
      apply: host.apply,
    };
  });

export const browserHost: Host = {
  languages: Effect.sync(() =>
    navigator.languages.length > 0 ? navigator.languages : [navigator.language],
  ),
  apply: (language) =>
    Effect.sync(() => {
      document.documentElement.lang = language;
    }),
};

export const layer: Layer.Layer<Locale, never, KeyValueStore.KeyValueStore> = Layer.effect(Locale)(
  make(browserHost),
);
