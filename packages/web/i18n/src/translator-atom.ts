import * as Atom from "effect/reactivity/Atom";
import * as Translator from "./translator.ts";

/**
 * The current translator for atoms that build words outside a component (rows, toasts). The
 * shell sets it with the language; an atom that reads it is computed again on a change.
 */
export const current: Atom.Writable<Translator.Translator> = Atom.make(Translator.english).pipe(
  Atom.keepAlive,
);
