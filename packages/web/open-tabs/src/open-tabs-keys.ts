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

export type Command = "up" | "down" | "save" | "copy" | "done" | "close" | "closeGroup" | "pick";

const letters: Readonly<Record<string, Command>> = {
  s: "save",
  c: "copy",
  e: "done",
  w: "close",
  x: "pick",
};

export const command = (press: Keyboard.KeyPress): Command | undefined => {
  if (press.handled || press.modal) return undefined;
  if (press.typing || press.metaKey || press.ctrlKey || press.altKey) return undefined;
  if (press.key === "ArrowUp") return "up";
  if (press.key === "ArrowDown") return "down";
  if (press.shiftKey) return press.key === "W" ? "closeGroup" : undefined;
  return letters[press.key.toLowerCase()];
};

export const listen = runtime.fn(
  ({
    enabled,
    run,
  }: {
    readonly enabled: () => boolean;
    readonly run: (command: Command) => void;
  }) =>
    Keyboard.Keyboard.use((keyboard) =>
      keyboard
        .presses((press) => enabled() && command(press) !== undefined)
        .pipe(
          Stream.runForEach((press) =>
            Effect.sync(() => {
              const next = command(press);
              if (next !== undefined) run(next);
            }),
          ),
        ),
    ),
);
