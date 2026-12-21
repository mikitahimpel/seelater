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
