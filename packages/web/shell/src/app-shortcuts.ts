import * as Keyboard from "@seelater/web-platform/keyboard";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Stream from "effect/Stream";

export const layer: Atom.Writable<Layer.Layer<Keyboard.Keyboard>> = Atom.make(
  WebPlatform.layerKeyboard,
).pipe(Atom.keepAlive);

const runtime = Atom.runtime((get) => get(layer));

export const searchField = "header input[type=search]";

export const commandBar: Atom.Writable<boolean> = Atom.make(false).pipe(Atom.keepAlive);

export const isCommandKey = (press: Keyboard.KeyPress): boolean =>
  !press.altKey &&
  !press.shiftKey &&
  press.key.toLowerCase() === "k" &&
  press.metaKey !== press.ctrlKey;

export const isShortcut = (press: Keyboard.KeyPress): boolean => {
  if (press.altKey || press.shiftKey) return false;
  if (press.key.toLowerCase() === "k" && press.metaKey !== press.ctrlKey) return true;
  return press.key === "/" && !press.typing && !press.metaKey && !press.ctrlKey;
};

export const goChordMillis = 1000;

export type Destination = "today";

const goKeys: Readonly<Record<string, Destination>> = { t: "today" };

export const listenGo = runtime.fn<{ readonly go: (destination: Destination) => void }>()(
  ({ go }) =>
    Keyboard.Keyboard.use((keyboard) => {
      let leaderAt = Number.NEGATIVE_INFINITY;
      const plain = (press: Keyboard.KeyPress) =>
        !press.typing &&
        !press.handled &&
        !press.modal &&
        !press.metaKey &&
        !press.ctrlKey &&
        !press.altKey &&
        !press.shiftKey;
      return keyboard
        .presses((press) => plain(press) && (press.key === "g" || press.key in goKeys))
        .pipe(
          Stream.runForEach((press) =>
            Effect.sync(() => {
              const now = Date.now();
              if (press.key === "g") {
                leaderAt = now;
                return;
              }
              const destination = goKeys[press.key];
              const armed = now - leaderAt <= goChordMillis;
              leaderAt = Number.NEGATIVE_INFINITY;
              if (armed && destination !== undefined) go(destination);
            }),
          ),
        );
    }),
);

export const listen = runtime.fn<void>()((_, get) =>
  Keyboard.Keyboard.use((keyboard) =>
    keyboard
      .presses(isShortcut)
      .pipe(
        Stream.runForEach((press) =>
          isCommandKey(press)
            ? Effect.sync(() => get.registry.set(commandBar, true))
            : keyboard.focus(searchField),
        ),
      ),
  ),
);
