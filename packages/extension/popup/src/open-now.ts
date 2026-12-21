import * as SaveAllTabs from "@seelater/ext-capture/save-all-tabs";
import type * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import type * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as PopupLink from "./popup-link.ts";

export const otherKey = "other";

export const iconsShown = 3;

const secondLevelLabels = new Set(["co", "com", "org", "net", "gov", "edu", "ac"]);

export interface OpenTab {
  readonly id: number;
  readonly title: string;
  readonly host: string;
  readonly favIconUrl: string | null;
}

export interface Group {
  readonly key: string;
  readonly label: string;
  readonly tabs: ReadonlyArray<OpenTab>;
}

export const registrableDomain = (host: string): string => {
  const labels = host.split(".");
  if (labels.length <= 2) return host;
  const [tld, second] = [labels.at(-1) ?? "", labels.at(-2) ?? ""];
  const keep = tld.length === 2 && secondLevelLabels.has(second) ? 3 : 2;
  return labels.slice(-keep).join(".");
};

const isWebTab = (tab: Tabs.Tab): boolean =>
  tab.url !== null && /^https?:/.test(tab.url) && !tab.incognito && !tab.hidden && !tab.pinned;

const toOpenTab = (tab: Tabs.Tab): OpenTab => {
  const host = PopupLink.host(tab.url ?? "");
  return { id: tab.id, title: tab.title?.trim() || host, host, favIconUrl: tab.favIconUrl };
};

export const groupTabs = (tabs: ReadonlyArray<Tabs.Tab>): ReadonlyArray<Group> => {
  const byDomain = new Map<string, Array<OpenTab>>();
  for (const tab of tabs.filter(isWebTab)) {
    const open = toOpenTab(tab);
    const key = registrableDomain(open.host);
    byDomain.set(key, [...(byDomain.get(key) ?? []), open]);
  }
  const groups: Array<Group> = [];
  const singles: Array<OpenTab> = [];
  for (const [key, members] of byDomain) {
    if (members.length > 1) groups.push({ key, label: key, tabs: members });
    else singles.push(...members);
  }
  groups.sort((a, b) => b.tabs.length - a.tabs.length || a.label.localeCompare(b.label));
  return singles.length === 0
    ? groups
    : [...groups, { key: otherKey, label: "Other", tabs: singles }];
};

export const load: Effect.Effect<ReadonlyArray<Group>, never, Tabs.Tabs> = Effect.flatMap(
  Tabs.Tabs,
  (tabs) => tabs.query(),
).pipe(
  Effect.map(groupTabs),
  Effect.orElseSucceed(() => []),
);

export const closeGroup = (ids: ReadonlyArray<number>): Effect.Effect<void, never, Tabs.Tabs> =>
  Effect.flatMap(Tabs.Tabs, (tabs) => tabs.remove(ids)).pipe(Effect.ignore({ log: "Warn" }));

export const saveGroup = (
  ids: ReadonlyArray<number>,
): Effect.Effect<
  SaveAllTabs.Saved,
  never,
  Tabs.Tabs | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient
> =>
  Effect.gen(function* () {
    const open = yield* (yield* Tabs.Tabs).query();
    return yield* SaveAllTabs.saveTabsAndClose(open.filter((tab) => ids.includes(tab.id)));
  }).pipe(
    Effect.catchTag("BrowserError", () =>
      Effect.succeed<SaveAllTabs.Saved>({
        total: 0,
        urls: [],
        created: [],
        problem: "Rejected",
      }),
    ),
  );
