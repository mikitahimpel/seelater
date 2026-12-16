import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as OpenTabsAtoms from "./open-tabs-atoms.ts";

export const run = (registry: AtomRegistry.AtomRegistry): (() => void) =>
  ApiAtoms.prefetch(registry, [OpenTabsAtoms.tabs]);
