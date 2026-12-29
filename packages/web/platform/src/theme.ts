import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as KeyValueStore from "effect/persistence/KeyValueStore";
import * as Queue from "effect/Queue";
import type * as Scope from "effect/Scope";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import * as ViewTransition from "./view-transition.ts";

export type Preference = "system" | "light" | "dark";

export type Scheme = "light" | "dark";

export const preferences: ReadonlyArray<Preference> = ["system", "light", "dark"];

export const defaultPreference: Preference = "system";

export const storageKey = "stash:theme";

export interface State {
  readonly preference: Preference;
  readonly scheme: Scheme;
}

export class Theme extends Context.Service<
  Theme,
  {
    readonly current: Effect.Effect<State>;
    readonly setPreference: (preference: Preference) => Effect.Effect<void>;
    readonly changes: Stream.Stream<State>;
  }
>()("@seelater/web-platform/Theme") {}

export interface Host {
  readonly systemScheme: Effect.Effect<Scheme>;
  readonly systemChanges: Stream.Stream<Scheme>;
  readonly apply: (scheme: Scheme) => Effect.Effect<void>;
}

interface Inner {
  readonly preference: Preference;
  readonly system: Scheme;
}

const isPreference = (value: unknown): value is Preference =>
  preferences.some((preference) => preference === value);

const resolve = (preference: Preference, system: Scheme): Scheme =>
  preference === "system" ? system : preference;

export const make = (
  host: Host,
): Effect.Effect<Theme["Service"], never, KeyValueStore.KeyValueStore | Scope.Scope> =>
  Effect.gen(function* () {
    const store = yield* KeyValueStore.KeyValueStore;
    const stored = yield* store.get(storageKey).pipe(Effect.orElseSucceed(() => undefined));
    const preference = isPreference(stored) ? stored : defaultPreference;
    const system = yield* host.systemScheme;
    const state = yield* SubscriptionRef.make<Inner>({ preference, system });
    const current = Effect.map(SubscriptionRef.get(state), (s) => ({
      preference: s.preference,
      scheme: resolve(s.preference, s.system),
    }));
    const update = (f: (s: Inner) => Inner) =>
      SubscriptionRef.updateAndGet(state, f).pipe(
        Effect.flatMap((s) => host.apply(resolve(s.preference, s.system))),
      );

    yield* host.apply(resolve(preference, system));
    yield* host.systemChanges.pipe(
      Stream.runForEach((scheme) => update((s) => ({ ...s, system: scheme }))),
      Effect.forkScoped,
    );

    return {
      current,
      setPreference: (preference) =>
        Effect.andThen(
          store.set(storageKey, preference).pipe(Effect.ignore),
          update((s) => ({ ...s, preference })),
        ),
      changes: SubscriptionRef.changes(state).pipe(
        Stream.map((s) => ({ preference: s.preference, scheme: resolve(s.preference, s.system) })),
        Stream.changesWith((a, b) => a.preference === b.preference && a.scheme === b.scheme),
      ),
    };
  });

interface ThemeTransition {
  readonly finished?: Promise<unknown>;
}

interface Startable {
  readonly startViewTransition?: (update: () => void) => ThemeTransition | undefined;
}

const showScheme = (root: HTMLElement, scheme: Scheme): void => {
  root.dataset["theme"] = scheme;
  root.classList.toggle("dark", scheme === "dark");
};

// apps/web/index.html sets the same attributes before the first paint, so the first apply finds
// them in place. A later change is one crossfade (styles.css sets its length), none when the
// browser can't or the user asked for reduced motion.
const applyToDocument = (scheme: Scheme): void => {
  const root = document.documentElement;
  const shown =
    root.dataset["theme"] === scheme && root.classList.contains("dark") === (scheme === "dark");
  if (shown) return;
  if (!ViewTransition.supported()) {
    showScheme(root, scheme);
    return;
  }
  root.dataset["themeSwitching"] = "";
  const transition = (document as Startable).startViewTransition?.(() => showScheme(root, scheme));
  const finished = transition?.finished ?? Promise.resolve();
  void finished.finally(() => {
    delete root.dataset["themeSwitching"];
  });
};

const darkQuery = "(prefers-color-scheme: dark)";

const schemeOf = (query: { readonly matches: boolean }): Scheme =>
  query.matches ? "dark" : "light";

export const browserHost: Host = {
  systemScheme: Effect.sync(() => schemeOf(window.matchMedia(darkQuery))),
  systemChanges: Stream.callback<Scheme>((queue) => {
    const query = window.matchMedia(darkQuery);
    const emit = () => Queue.offerUnsafe(queue, schemeOf(query));
    return Effect.acquireRelease(
      Effect.sync(() => query.addEventListener("change", emit)),
      () => Effect.sync(() => query.removeEventListener("change", emit)),
    );
  }),
  apply: (scheme) => Effect.sync(() => applyToDocument(scheme)),
};

export const layer: Layer.Layer<Theme, never, KeyValueStore.KeyValueStore> = Layer.effect(Theme)(
  make(browserHost),
);
