import * as Keyboard from "@seelater/web-platform/keyboard";
import * as Effect from "effect/Effect";
import * as Atom from "effect/reactivity/Atom";
import * as Stream from "effect/Stream";
import * as InboxShortcuts from "../list/inbox-shortcuts.ts";

export type Command = "edit" | "open" | "done" | "share";

const commands: Readonly<Record<string, Command>> = {
  e: "edit",
  o: "open",
  d: "done",
  s: "share",
};

export const command = (press: Keyboard.KeyPress): Command | undefined => {
  if (
    press.typing ||
    press.handled ||
    press.modal ||
    press.metaKey ||
    press.ctrlKey ||
    press.altKey ||
    press.key.length !== 1
  ) {
    return undefined;
  }
  return commands[press.key.toLowerCase()];
};

const runtime = Atom.runtime((get) => get(InboxShortcuts.keyboard));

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
