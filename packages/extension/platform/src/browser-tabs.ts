import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { BrowserError, tryCall } from "./browser-error.ts";

export interface Tab {
  readonly id: number;
  readonly windowId: number;
  readonly url: string | null;
  readonly title: string | null;
  readonly favIconUrl: string | null;
  readonly active: boolean;
  readonly pinned: boolean;
  readonly hidden: boolean;
  readonly incognito: boolean;
  readonly lastAccessed: number | null;
  readonly groupId: number | null;
  readonly containerId: string | null;
}

export interface TabsFilter {
  readonly windowId?: number;
  readonly currentWindow?: boolean;
  readonly active?: boolean;
  readonly pinned?: boolean;
  readonly hidden?: boolean;
}

export class Tabs extends Context.Service<
  Tabs,
  {
    readonly query: (filter?: TabsFilter) => Effect.Effect<ReadonlyArray<Tab>, BrowserError>;
    readonly current: Effect.Effect<Option.Option<Tab>, BrowserError>;
    readonly remove: (ids: ReadonlyArray<number>) => Effect.Effect<void, BrowserError>;
    readonly open: (url: string) => Effect.Effect<void, BrowserError>;
    readonly focus: (id: number) => Effect.Effect<void, BrowserError>;
    readonly createBlank: (windowId: number) => Effect.Effect<Tab, BrowserError>;
    readonly changed: Stream.Stream<void>;
  }
>()("@seelater/ext-platform/Tabs") {}

const containerPrefix = "firefox-container-";

const containerOf = (cookieStoreId: string | undefined): string | null =>
  cookieStoreId?.startsWith(containerPrefix) === true ? cookieStoreId : null;

const fromBrowser = (tab: browser.tabs.Tab): Option.Option<Tab> =>
  tab.id === undefined || tab.id === browser.tabs.TAB_ID_NONE || tab.windowId === undefined
    ? Option.none()
    : Option.some({
        id: tab.id,
        windowId: tab.windowId,
        url: tab.url ?? null,
        title: tab.title ?? null,
        favIconUrl: tab.favIconUrl ?? null,
        active: tab.active,
        pinned: tab.pinned,
        hidden: tab.hidden ?? false,
        incognito: tab.incognito === true,
        lastAccessed: tab.lastAccessed ?? null,
        groupId: tab.groupId === undefined || tab.groupId < 0 ? null : tab.groupId,
        containerId: containerOf(tab.cookieStoreId),
      });

const queryInfo = (filter: TabsFilter): browser.tabs._QueryQueryInfo => {
  const info: browser.tabs._QueryQueryInfo = {};
  if (filter.windowId !== undefined) info.windowId = filter.windowId;
  if (filter.currentWindow !== undefined) info.currentWindow = filter.currentWindow;
  if (filter.active !== undefined) info.active = filter.active;
  if (filter.pinned !== undefined) info.pinned = filter.pinned;
  if (filter.hidden !== undefined) info.hidden = filter.hidden;
  return info;
};

const relevantUpdate = (change: browser.tabs._OnUpdatedChangeInfo) =>
  change.url !== undefined ||
  change.title !== undefined ||
  change.hidden !== undefined ||
  change.pinned !== undefined ||
  change.favIconUrl !== undefined ||
  (change as { readonly groupId?: number }).groupId !== undefined ||
  change.status === "complete";

const tabEvents = (): ReadonlyArray<WebExtEvent<() => void>> =>
  [
    browser.tabs.onCreated,
    browser.tabs.onRemoved,
    browser.tabs.onMoved,
    browser.tabs.onAttached,
    browser.tabs.onReplaced,
    browser.tabs.onActivated,
    browser.tabs.onUpdated,
    browser.windows?.onRemoved,
  ].filter((event) => event !== undefined) as ReadonlyArray<WebExtEvent<() => void>>;

export const wakeOnTabChanges = (): void => {
  const noop = () => {};
  for (const event of tabEvents()) event.addListener(noop);
};

const changed = Stream.callback<void>((queue) => {
  const notify = () => Queue.offerUnsafe(queue, undefined);
  const onUpdated = (_id: number, change: browser.tabs._OnUpdatedChangeInfo) => {
    if (relevantUpdate(change)) notify();
  };
  const events = tabEvents().filter((event) => event !== browser.tabs.onUpdated);
  const groups = "tabGroups" in browser ? browser.tabGroups : undefined;
  const groupEvents = (
    groups === undefined ? [] : [groups.onUpdated, groups.onRemoved]
  ) as ReadonlyArray<WebExtEvent<() => void>>;
  const containers = "contextualIdentities" in browser ? browser.contextualIdentities : undefined;
  const containerEvents = (
    containers === undefined ? [] : [containers.onUpdated, containers.onRemoved]
  ) as ReadonlyArray<WebExtEvent<() => void>>;
  const listened = [...events, ...groupEvents, ...containerEvents];
  return Effect.acquireRelease(
    Effect.sync(() => {
      for (const event of listened) event.addListener(notify);
      browser.tabs.onUpdated.addListener(onUpdated);
    }),
    () =>
      Effect.sync(() => {
        for (const event of listened) event.removeListener(notify);
        browser.tabs.onUpdated.removeListener(onUpdated);
      }),
  );
});

const query = (filter: TabsFilter = {}) =>
  Effect.map(
    tryCall("tabs.query", () => browser.tabs.query(queryInfo(filter))),
    (tabs) => tabs.flatMap((tab) => Option.toArray(fromBrowser(tab))),
  );

export const layer: Layer.Layer<Tabs> = Layer.succeed(Tabs)({
  query,
  current: Effect.map(query({ active: true, currentWindow: true }), (tabs) =>
    Option.fromNullishOr(tabs[0]),
  ),
  remove: (ids) =>
    ids.length === 0 ? Effect.void : tryCall("tabs.remove", () => browser.tabs.remove([...ids])),
  open: (url) =>
    tryCall("tabs.create", () => browser.tabs.create({ url, active: true })).pipe(Effect.asVoid),
  focus: (id) =>
    tryCall("tabs.update", () => browser.tabs.update(id, { active: true })).pipe(
      Effect.flatMap((tab) =>
        tab.windowId === undefined
          ? Effect.void
          : tryCall("windows.update", () =>
              browser.windows.update(tab.windowId!, { focused: true }),
            ),
      ),
      Effect.asVoid,
    ),
  createBlank: (windowId) =>
    tryCall("tabs.create", () => browser.tabs.create({ windowId, active: false })).pipe(
      Effect.flatMap((tab) =>
        Option.match(fromBrowser(tab), {
          onNone: () => Effect.fail(new BrowserError({ api: "tabs.create", cause: "No tab id" })),
          onSome: Effect.succeed,
        }),
      ),
    ),
  changed,
});
