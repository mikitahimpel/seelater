import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";

export const unauthenticated: Atom.Writable<number> = Atom.make(0).pipe(Atom.keepAlive);

export const emit = (registry: AtomRegistry.AtomRegistry): void =>
  registry.update(unauthenticated, (count) => count + 1);

export const onUnauthenticated = (
  registry: AtomRegistry.AtomRegistry,
  listener: () => void,
): (() => void) => {
  let last = registry.get(unauthenticated);
  return registry.subscribe(unauthenticated, (count) => {
    if (count > last) listener();
    last = count;
  });
};
