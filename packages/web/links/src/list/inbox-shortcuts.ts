import * as Keyboard from "@seelater/web-platform/keyboard";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Stream from "effect/Stream";

export const keyboard: Atom.Writable<Layer.Layer<Keyboard.Keyboard>> = Atom.make(
  Layer.succeed(Keyboard.Keyboard)({
    presses: () => Stream.never,
    focus: () => Effect.succeed(false),
  }),
).pipe(Atom.keepAlive);

const runtime = Atom.runtime((get) => get(keyboard));

export type Command = "previous" | "next" | "open" | "done";

const commands: Readonly<Record<string, Command>> = {
  ArrowUp: "previous",
  ArrowDown: "next",
  Enter: "open",
  e: "done",
  d: "done",
};

export const command = (press: Keyboard.KeyPress): Command | undefined => {
  if (
    press.typing ||
    press.handled ||
    press.modal ||
    press.metaKey ||
    press.ctrlKey ||
    press.altKey
  ) {
    return undefined;
  }
  const found = commands[press.key.length === 1 ? press.key.toLowerCase() : press.key];
  return found === "open" && press.control ? undefined : found;
};

export const listen = runtime.fn(({ run }: { readonly run: (command: Command) => void }) =>
  Keyboard.Keyboard.use((keyboard) =>
    keyboard
      .presses((press) => command(press) !== undefined)
      .pipe(
        Stream.runForEach((press) => {
          const found = command(press);
          return found === undefined ? Effect.void : Effect.sync(() => run(found));
        }),
      ),
  ),
);
