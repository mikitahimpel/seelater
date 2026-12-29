import { Check, Undo2 } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type { Component } from "vue";

export const toggled = (link: Link.Link): Link.LinkStatus =>
  link.status === "done" ? "seen" : "done";

export const opened = (link: Link.Link): Link.LinkStatus | undefined =>
  link.status === "new" ? "seen" : undefined;

export const doneKeys = ["E", "D"] as const;

export interface DoneAction {
  readonly label: Catalogs.MessageKey;
  readonly icon: Component;
}

export const done = (link: Link.Link): DoneAction =>
  link.status === "done"
    ? { label: "links.notDone", icon: Undo2 }
    : { label: "links.done", icon: Check };

export const keyshortcuts = doneKeys.join(" ");
