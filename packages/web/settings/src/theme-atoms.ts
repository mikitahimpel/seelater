import * as WebPlatform from "@seelater/web-platform/live";
import * as Theme from "@seelater/web-platform/theme";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Stream from "effect/Stream";

export const layer: Atom.Writable<Layer.Layer<Theme.Theme>> = Atom.make(
  WebPlatform.layerTheme,
).pipe(Atom.keepAlive);

const runtime = Atom.runtime((get) => get(layer));

export const state = runtime
  .atom(Stream.unwrap(Theme.Theme.use((theme) => Effect.succeed(theme.changes))))
  .pipe(Atom.keepAlive);

export const setPreference = runtime.fn((preference: Theme.Preference) =>
  Theme.Theme.use((theme) => theme.setPreference(preference)),
);
