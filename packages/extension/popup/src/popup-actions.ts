import type * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import type * as Live from "@seelater/ext-platform/live";
import * as OpenSeeLater from "./open-seelater.ts";
import type * as PopupLink from "./popup-link.ts";
import * as PopupView from "./popup-view.ts";
import * as SavePage from "./save-page.ts";
import type * as ManagedRuntime from "effect/ManagedRuntime";

export interface Actions {
  readonly page: () => Promise<PopupView.Page | null>;
  readonly load: () => Promise<PopupView.View>;
  readonly save: (space: Space.Space | null) => Promise<SavePage.SaveResult>;
  readonly setStatus: (id: Link.LinkId, status: Link.LinkStatus) => Promise<SavePage.StatusResult>;
  readonly undo: (id: Link.LinkId) => Promise<SavePage.UndoResult>;
  readonly watch: (id: Link.LinkId, onUpdate: (link: PopupLink.PopupLink) => void) => Promise<void>;
  readonly catchUp: (
    links: ReadonlyArray<PopupLink.PopupLink>,
    onUpdate: (link: PopupLink.PopupLink) => void,
  ) => Promise<void>;
  readonly openSeeLater: (webOrigin: string) => Promise<void>;
  readonly search: (webOrigin: string, query: string) => Promise<void>;
  readonly openLink: (link: PopupLink.PopupLink) => Promise<void>;
  readonly connect: () => Promise<void>;
}

export const make = (runtime: ManagedRuntime.ManagedRuntime<Live.Services, never>): Actions => ({
  page: () => runtime.runPromise(PopupView.currentPage),
  load: () => runtime.runPromise(PopupView.load),
  save: (space) => runtime.runPromise(SavePage.save(space)),
  setStatus: (id, status) => runtime.runPromise(SavePage.setStatus(id, status)),
  undo: (id) => runtime.runPromise(SavePage.undo(id)),
  watch: (id, onUpdate) => runtime.runPromise(SavePage.watch(id, onUpdate)),
  catchUp: (links, onUpdate) => runtime.runPromise(PopupView.catchUp(links, onUpdate)),
  openSeeLater: (webOrigin) => runtime.runPromise(OpenSeeLater.openSeeLater(webOrigin)),
  search: (webOrigin, query) => runtime.runPromise(OpenSeeLater.search(webOrigin, query)),
  openLink: (link) => runtime.runPromise(OpenSeeLater.openLink(link.url, link.space)),
  connect: () => runtime.runPromise(OpenSeeLater.connect),
});
