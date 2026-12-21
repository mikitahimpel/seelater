import * as Link from "@seelater/contracts-domain/link";
import * as TabsGroup from "@seelater/contracts-api/tabs";
import * as SaveAllTabs from "@seelater/ext-capture/save-all-tabs";
import type * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as PopupLink from "./popup-link.ts";

const decodeUrl = Schema.decodeUnknownOption(Link.Url);

export const otherKey = "other";

export const iconsShown = 3;

const secondLevelLabels = new Set(["co", "com", "org", "net", "gov", "edu", "ac"]);

export interface OpenTab {
  readonly id: number;
  readonly url: string;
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
  const url = tab.url ?? "";
  const host = PopupLink.host(url);
  return { id: tab.id, url, title: tab.title?.trim() || host, host, favIconUrl: tab.favIconUrl };
};

export const groupTabs = (
  tabs: ReadonlyArray<Tabs.Tab>,
  topics: ReadonlyMap<string, string> = new Map(),
): ReadonlyArray<Group> => {
  const byKey = new Map<string, { label: string; tabs: Array<OpenTab> }>();
  for (const tab of tabs.filter(isWebTab)) {
    const open = toOpenTab(tab);
    const topic = topics.get(open.url)?.trim();
    const label = topic === undefined || topic === "" ? registrableDomain(open.host) : topic;
    const key = `${topic === undefined || topic === "" ? "domain" : "topic"}:${label.toLowerCase()}`;
    const group = byKey.get(key) ?? { label, tabs: [] };
    group.tabs.push(open);
    byKey.set(key, group);
  }
  const groups: Array<Group> = [];
  const singles: Array<OpenTab> = [];
  for (const [key, { label, tabs: members }] of byKey) {
    if (members.length > 1) groups.push({ key, label, tabs: members });
    else singles.push(...members);
  }
  groups.sort((a, b) => b.tabs.length - a.tabs.length || a.label.localeCompare(b.label));
  return singles.length === 0
    ? groups
    : [...groups, { key: otherKey, label: "Other", tabs: singles }];
};

const fetchTopics = (
  urls: ReadonlyArray<string>,
  known: Map<string, string>,
): Effect.Effect<void, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const wanted = [...new Set(urls)]
      .filter((url) => !known.has(url))
      .flatMap((url) => Option.toArray(decodeUrl(url)))
      .slice(0, TabsGroup.maxTopicTabs);
    if (wanted.length === 0) return;
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const { topics } = yield* client.tabs.topics({ payload: { urls: wanted } });
    for (const entry of topics) known.set(entry.url, entry.topic);
  }).pipe(Effect.ignore);

export const load = (
  known: Map<string, string> = new Map(),
): Effect.Effect<ReadonlyArray<Group>, never, Tabs.Tabs | SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const tabs = (yield* (yield* Tabs.Tabs).query()).filter(isWebTab);
    yield* fetchTopics(
      tabs.flatMap((tab) => (tab.url === null ? [] : [tab.url])),
      known,
    );
    return groupTabs(tabs, known);
  }).pipe(Effect.orElseSucceed(() => []));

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
