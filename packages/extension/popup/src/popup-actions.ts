import type * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import type * as Live from "@seelater/ext-platform/live";
import * as SaveAllTabs from "@seelater/ext-capture/save-all-tabs";
import * as UseWithClaude from "./use-with-claude.ts";
import * as OpenNow from "./open-now.ts";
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
  readonly saveAllTabs: () => Promise<SaveAllTabs.Saved>;
  readonly undoSaveAll: (ids: ReadonlyArray<Link.LinkId>) => Promise<boolean>;
  readonly searchStore: (query: string) => Promise<ReadonlyArray<PopupLink.PopupLink>>;
  readonly openToday: (webOrigin: string) => Promise<void>;
  readonly copyConnector: (address: string) => Promise<boolean>;
  readonly openGuide: (webOrigin: string) => Promise<void>;
  readonly openNow: () => Promise<ReadonlyArray<OpenNow.Group>>;
  readonly closeGroup: (ids: ReadonlyArray<number>) => Promise<void>;
  readonly saveGroup: (ids: ReadonlyArray<number>) => Promise<SaveAllTabs.Saved>;
  readonly openSeeLater: (webOrigin: string) => Promise<void>;
  readonly search: (webOrigin: string, query: string) => Promise<void>;
  readonly openLink: (link: PopupLink.PopupLink) => Promise<void>;
  readonly connect: () => Promise<void>;
}

export const make = (runtime: ManagedRuntime.ManagedRuntime<Live.Services, never>): Actions => {
  const topics = new Map<string, string>();
  return {
    page: () => runtime.runPromise(PopupView.currentPage),
    load: () => runtime.runPromise(PopupView.load),
    save: (space) => runtime.runPromise(SavePage.save(space)),
    setStatus: (id, status) => runtime.runPromise(SavePage.setStatus(id, status)),
    undo: (id) => runtime.runPromise(SavePage.undo(id)),
    watch: (id, onUpdate) => runtime.runPromise(SavePage.watch(id, onUpdate)),
    catchUp: (links, onUpdate) => runtime.runPromise(PopupView.catchUp(links, onUpdate)),
    saveAllTabs: () => runtime.runPromise(SaveAllTabs.saveAll),
    undoSaveAll: (ids) => runtime.runPromise(SaveAllTabs.undo(ids)),
    searchStore: (query) => runtime.runPromise(PopupView.searchStore(query)),
    openToday: (webOrigin) => runtime.runPromise(OpenSeeLater.openToday(webOrigin)),
    copyConnector: (address) => runtime.runPromise(UseWithClaude.copy(address)),
    openGuide: (webOrigin) => runtime.runPromise(OpenSeeLater.openGuide(webOrigin)),
    openNow: () => runtime.runPromise(OpenNow.load(topics)),
    closeGroup: (ids) => runtime.runPromise(OpenNow.closeGroup(ids)),
    saveGroup: (ids) => runtime.runPromise(OpenNow.saveGroup(ids)),
    openSeeLater: (webOrigin) => runtime.runPromise(OpenSeeLater.openSeeLater(webOrigin)),
    search: (webOrigin, query) => runtime.runPromise(OpenSeeLater.search(webOrigin, query)),
    openLink: (link) => runtime.runPromise(OpenSeeLater.openLink(link.url, link.space)),
    connect: () => runtime.runPromise(OpenSeeLater.connect),
  };
};
