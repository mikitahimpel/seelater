import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as LinksAtoms from "./links-atoms.ts";
import * as SavedRead from "./list/saved-read.ts";

export const run = (registry: AtomRegistry.AtomRegistry): (() => void) =>
  ApiAtoms.prefetch(registry, [
    LinksAtoms.feed(LinksAtoms.defaultFilters),
    LinksAtoms.anySaved,
    LinksAtoms.devices,
    SavedRead.recent,
  ]);
