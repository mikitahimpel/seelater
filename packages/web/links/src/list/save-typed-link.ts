import * as AtomVue from "@effect/atom-vue";
import type * as Link from "@seelater/contracts-domain/link";
import * as Exit from "effect/Exit";
import * as LinksAtoms from "../links-atoms.ts";

export const useSaveTypedLink = () => {
  const registry = AtomVue.injectRegistry();
  const save = AtomVue.useAtomSet(() => LinksAtoms.saveLink, { mode: "promiseExit" });
  return async (url: Link.Url): Promise<boolean> => {
    const entry = LinksAtoms.addPending(registry, url);
    const exit = await save(url);
    if (Exit.isFailure(exit)) {
      LinksAtoms.dropPending(registry, entry.key);
      return false;
    }
    LinksAtoms.markSaved(registry, entry.key);
    LinksAtoms.selectWhenListed(registry, exit.value.id);
    return true;
  };
};
