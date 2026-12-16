import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { tryCall, type BrowserError } from "./browser-error.ts";

export interface Command {
  readonly name: string;
  readonly description: string | null;
  readonly shortcut: string | null;
}

export class Commands extends Context.Service<
  Commands,
  {
    readonly list: Effect.Effect<ReadonlyArray<Command>, BrowserError>;
    readonly triggered: Stream.Stream<string>;
  }
>()("@seelater/ext-platform/Commands") {}

export const layer: Layer.Layer<Commands> = Layer.succeed(Commands)({
  list: Effect.map(
    tryCall("commands.getAll", () => browser.commands.getAll()),
    (commands) =>
      commands.flatMap((command) =>
        command.name === undefined
          ? []
          : [
              {
                name: command.name,
                description: command.description || null,
                shortcut: command.shortcut || null,
              },
            ],
      ),
  ),
  triggered: Stream.callback<string>((queue) => {
    const listener = (name: string) => Queue.offerUnsafe(queue, name);
    return Effect.acquireRelease(
      Effect.sync(() => browser.commands.onCommand.addListener(listener)),
      () => Effect.sync(() => browser.commands.onCommand.removeListener(listener)),
    );
  }),
});
