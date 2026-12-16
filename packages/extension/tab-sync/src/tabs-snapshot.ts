import type * as Space from "@seelater/contracts-domain/space";
import type * as Tab from "@seelater/contracts-domain/tab";
import * as Link from "@seelater/contracts-domain/link";
import type * as BrowserTabs from "@seelater/ext-platform/browser-tabs";
import * as DateTime from "effect/DateTime";
import * as Hash from "effect/Hash";
import * as Schema from "effect/Schema";

const isUrl = Schema.is(Link.Url);

export interface Seen {
  readonly url: string | null;
  readonly at: number;
}

export type OpenedAt = ReadonlyMap<number, Seen>;

export const isReported = (tab: BrowserTabs.Tab): tab is BrowserTabs.Tab & { url: string } =>
  !tab.incognito && tab.url !== null && isUrl(tab.url);

export const trackOpened = (
  known: OpenedAt,
  tabs: ReadonlyArray<BrowserTabs.Tab>,
  now: number,
): OpenedAt =>
  new Map(
    tabs.map((tab) => {
      const seen = known.get(tab.id);
      return [
        tab.id,
        seen !== undefined && seen.url === tab.url
          ? seen
          : { url: tab.url, at: Math.min(now, tab.lastAccessed ?? now) },
      ];
    }),
  );

export const fromTabs = (
  tabs: ReadonlyArray<BrowserTabs.Tab>,
  now: DateTime.Utc,
  openedAt: OpenedAt = new Map(),
  spaces: ReadonlyMap<number, Space.Space> = new Map(),
): ReadonlyArray<Tab.OpenTab> =>
  tabs.filter(isReported).map((tab) => {
    const opened = openedAt.get(tab.id)?.at;
    const space = spaces.get(tab.id);
    return {
      url: tab.url as Link.Url,
      title: tab.title,
      openedAt: opened === undefined ? null : DateTime.makeUnsafe(opened),
      lastSeenAt: now,
      ...(tab.lastAccessed === null ? {} : { lastActiveAt: DateTime.makeUnsafe(tab.lastAccessed) }),
      window: { id: String(tab.windowId) },
      ...(space === undefined ? {} : { space }),
      ...(tab.favIconUrl !== null && isUrl(tab.favIconUrl)
        ? { faviconUrl: tab.favIconUrl as Link.Url }
        : {}),
    };
  });

const seconds = (at: DateTime.Utc | null | undefined) =>
  at === null || at === undefined ? null : Math.floor(DateTime.toEpochMillis(at) / 1000);

export const hash = (tabs: ReadonlyArray<Tab.OpenTab>): number =>
  Hash.string(
    JSON.stringify(
      tabs.map((tab) => [
        tab.url,
        tab.title,
        tab.window?.id ?? null,
        tab.space?.name ?? null,
        tab.space?.color ?? null,
        tab.faviconUrl ?? null,
        seconds(tab.lastActiveAt),
      ]),
    ),
  );
