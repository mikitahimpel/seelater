import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";

export interface KeyPress {
  readonly key: string;
  readonly metaKey: boolean;
  readonly ctrlKey: boolean;
  readonly altKey: boolean;
  readonly shiftKey: boolean;
  readonly typing: boolean;
  readonly control: boolean;
  readonly handled: boolean;
  readonly modal: boolean;
}

export class Keyboard extends Context.Service<
  Keyboard,
  {
    readonly presses: (match: (press: KeyPress) => boolean) => Stream.Stream<KeyPress>;
    readonly focus: (selector: string) => Effect.Effect<boolean>;
  }
>()("@seelater/web-platform/Keyboard") {}

const textField =
  "input:not([type=button],[type=checkbox],[type=radio],[type=reset],[type=submit]), textarea, select, [contenteditable]:not([contenteditable=false])";

const control =
  "a[href], button, summary, [role=button], [role=link], [role=radio], [role=tab], [role=checkbox], [role=menuitem], [role=option]";

const openDialog =
  "[role=dialog][data-state=open], [role=alertdialog][data-state=open], [role=menu][data-state=open]";

const matches = (target: EventTarget | null, selector: string): boolean =>
  target !== null &&
  "matches" in target &&
  typeof target.matches === "function" &&
  target.matches(selector) === true;

export const layer: Layer.Layer<Keyboard> = Layer.succeed(Keyboard)({
  presses: (match) =>
    Stream.callback<KeyPress>((queue) => {
      const onKeydown = (event: KeyboardEvent) => {
        if (event.isComposing) return;
        const press: KeyPress = {
          key: event.key,
          metaKey: event.metaKey,
          ctrlKey: event.ctrlKey,
          altKey: event.altKey,
          shiftKey: event.shiftKey,
          typing: matches(event.target, textField),
          control: matches(event.target, control),
          handled: event.defaultPrevented,
          modal: document.querySelector(openDialog) !== null,
        };
        if (!match(press)) return;
        event.preventDefault();
        Queue.offerUnsafe(queue, press);
      };
      return Effect.acquireRelease(
        Effect.sync(() => document.addEventListener("keydown", onKeydown)),
        () => Effect.sync(() => document.removeEventListener("keydown", onKeydown)),
      );
    }),
  focus: (selector) =>
    Effect.sync(() => {
      const element = document.querySelector<HTMLElement>(selector);
      element?.focus();
      return element !== null;
    }),
});
