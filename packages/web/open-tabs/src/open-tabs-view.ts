import type * as TabsGroup from "@seelater/contracts-api/tabs";
import * as Device from "@seelater/contracts-domain/device";
import type * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import type * as Tab from "@seelater/contracts-domain/tab";
import type * as Translator from "@seelater/web-i18n/translator";
import * as DateTime from "effect/DateTime";

export interface Hidden {
  readonly deviceId: Device.DeviceId;
  readonly url: Link.Url;
  readonly since: DateTime.Utc;
}

export interface Age {
  readonly label: string | null;
  readonly ms: number | null;
  readonly stale: boolean;
}

export interface SavedMark {
  readonly id: Link.LinkId;
  readonly imageUrl: Link.Url | null;
}

export interface TabRow {
  readonly key: string;
  readonly deviceId: Device.DeviceId;
  readonly deviceName: string;
  readonly controlled: boolean;
  readonly silent: boolean;
  readonly url: Link.Url;
  readonly host: string;
  readonly title: string | null;
  readonly age: Age;
  readonly active: string | null;
  readonly windowId: string | null;
  readonly space: Space.Space | null;
  readonly topic: string | null;
  readonly saved: SavedMark | null;
}

export interface WindowInfo {
  readonly id: string;
  readonly name: string | null;
  readonly space: boolean;
}

export const partOf = (tab: Tab.OpenTab): WindowInfo | null => {
  if (tab.space !== undefined) {
    return { id: `space:${tab.space.name.toLowerCase()}`, name: tab.space.name, space: true };
  }
  if (tab.window === undefined) return null;
  return { id: `window:${tab.window.id}`, name: tab.window.name ?? null, space: false };
};

export interface DeviceGroup {
  readonly device: Device.Device;
  readonly windows: ReadonlyArray<WindowInfo>;
  readonly reportedAt: DateTime.Utc | null;
  readonly silentSince: DateTime.Utc | null;
  readonly tabs: ReadonlyArray<TabRow>;
}

const minute = 60_000;
const hour = 60 * minute;
export const day = 24 * hour;

export const staleAfterDays = 7;

const span = (ms: number, translator: Translator.Translator): string | null =>
  ms < minute
    ? null
    : ms < hour
      ? translator.t("tabs.span.minutes", { count: Math.floor(ms / minute) })
      : ms < day
        ? translator.t("tabs.span.hours", { count: Math.floor(ms / hour) })
        : translator.t("tabs.span.days", { count: Math.floor(ms / day) });

const since = (at: DateTime.Utc, now: DateTime.Utc): number =>
  Math.max(0, DateTime.toEpochMillis(now) - DateTime.toEpochMillis(at));

export const age = (
  openedAt: DateTime.Utc | null,
  now: DateTime.Utc,
  translator: Translator.Translator,
): Age => {
  if (openedAt === null) return { label: null, ms: null, stale: false };
  const ms = since(openedAt, now);
  const open = span(ms, translator);
  const label =
    open === null
      ? translator.t("tabs.age.openNow")
      : translator.t("tabs.age.open", { span: open });
  return { label, ms, stale: ms >= staleAfterDays * day };
};

export const active = (
  lastActiveAt: DateTime.Utc | undefined,
  now: DateTime.Utc,
  translator: Translator.Translator,
): string | null => {
  if (lastActiveAt === undefined) return null;
  const ago = span(since(lastActiveAt, now), translator);
  return ago === null
    ? translator.t("tabs.active.now")
    : translator.t("tabs.active.ago", { span: ago });
};

export const synced = (
  reportedAt: DateTime.Utc | null,
  now: DateTime.Utc,
  translator: Translator.Translator,
): string => {
  if (reportedAt === null) return translator.t("tabs.synced.never");
  const ago = span(since(reportedAt, now), translator);
  return ago === null
    ? translator.t("tabs.synced.now")
    : translator.t("tabs.synced.ago", { span: ago });
};

const takesCommands = (device: Device.Device): boolean =>
  Device.isBrowserExtension(device.kind) && device.mode === "control";

const kindNames: Readonly<Record<Device.DeviceKind, string | null>> = {
  zen: "Zen",
  chromium: null,
  ios: null,
  "mac-agent": null,
};

// English dates here read day first ("22 Nov", docs/design.md); other languages use their own.
const dateLocale = (language: string): string => (language === "en" ? "en-GB" : language);

export const shortDate = (at: DateTime.Utc, translator: Translator.Translator): string =>
  DateTime.format(at, { locale: dateLocale(translator.language), day: "numeric", month: "short" });

export const silenceBanner = (
  device: Device.Device,
  since: DateTime.Utc,
  translator: Translator.Translator,
): string =>
  translator.t("tabs.silent", {
    device: deviceTitle(device, translator),
    date: shortDate(since, translator),
  });

export const deviceTitle = (device: Device.Device, translator: Translator.Translator): string => {
  const kind = kindNames[device.kind];
  return kind === null || device.name.toLowerCase().includes(kind.toLowerCase())
    ? device.name
    : translator.t("tabs.deviceOn", { kind, device: device.name });
};

const host = (url: string): string => {
  try {
    return new URL(url).hostname.replace(/^www\./, "") || url;
  } catch {
    return url;
  }
};

export const pageKey = (url: string): string => {
  try {
    const parsed = new URL(url);
    parsed.hash = "";
    return parsed.href.replace(/\/$/, "");
  } catch {
    return url;
  }
};

export type SavedIndex = ReadonlyMap<string, SavedMark>;

const mark = (link: {
  readonly id: Link.LinkId;
  readonly imageUrl: Link.Url | null;
}): SavedMark => ({
  id: link.id,
  imageUrl: link.imageUrl,
});

export const savedIndex = (links: Iterable<Link.Link>): SavedIndex => {
  const index = new Map<string, SavedMark>();
  for (const link of links) {
    for (const url of [link.url, link.canonicalUrl]) {
      if (url === null) continue;
      const key = pageKey(url);
      if (!index.has(key)) index.set(key, mark(link));
    }
  }
  return index;
};

const isHidden = (
  hidden: ReadonlyArray<Hidden>,
  snapshot: Tab.TabsSnapshot,
  tab: Tab.OpenTab,
): boolean =>
  hidden.some(
    (entry) =>
      entry.deviceId === snapshot.deviceId &&
      entry.url === tab.url &&
      !DateTime.isGreaterThan(snapshot.takenAt, entry.since),
  );

export interface SavedOverlay {
  readonly index: SavedIndex;
  readonly deleted: ReadonlySet<string>;
}

export const noOverlay: SavedOverlay = { index: new Map(), deleted: new Set() };

const windowsOf = (tabs: ReadonlyArray<Tab.OpenTab>): ReadonlyArray<WindowInfo> => {
  const seen = new Map<string, WindowInfo>();
  for (const tab of tabs) {
    const part = partOf(tab);
    if (part !== null && !seen.has(part.id)) seen.set(part.id, part);
  }
  return [...seen.values()];
};

export const group = (
  all: TabsGroup.AllTabs,
  options: {
    readonly hidden: ReadonlyArray<Hidden>;
    readonly saved?: SavedOverlay;
    readonly now: DateTime.Utc;
    readonly translator: Translator.Translator;
  },
): ReadonlyArray<DeviceGroup> => {
  const overlay = options.saved ?? noOverlay;
  return all.devices.map(({ device, snapshot, saved, lastSeenAt, silent }) => {
    const silentSince = silent === true ? (lastSeenAt ?? snapshot?.takenAt ?? null) : null;
    const isSilent = silent === true;
    const byUrl = new Map<string, SavedMark>(
      (saved ?? []).map((tab) => [tab.url, { id: tab.linkId, imageUrl: tab.imageUrl }]),
    );
    const savedAs = (url: string): SavedMark | null => {
      const known = overlay.index.get(pageKey(url)) ?? byUrl.get(url) ?? null;
      return known === null || overlay.deleted.has(known.id) ? null : known;
    };
    const seen = new Map<string, number>();
    return {
      device,
      windows: snapshot === null ? [] : windowsOf(snapshot.tabs),
      reportedAt: snapshot?.takenAt ?? null,
      silentSince,
      tabs:
        snapshot === null
          ? []
          : snapshot.tabs
              .map((tab) => {
                const nth = seen.get(tab.url) ?? 0;
                seen.set(tab.url, nth + 1);
                return { tab, nth };
              })
              .filter(({ tab }) => !isHidden(options.hidden, snapshot, tab))
              .map(({ tab, nth }) => ({
                key: `${device.id}#${tab.url}#${nth}`,
                deviceId: device.id,
                deviceName: device.name,
                controlled: takesCommands(device),
                silent: isSilent,
                url: tab.url,
                host: host(tab.url),
                title: tab.title,
                age: isSilent
                  ? { ...age(tab.openedAt, options.now, options.translator), stale: false }
                  : age(tab.openedAt, options.now, options.translator),
                active: active(tab.lastActiveAt, options.now, options.translator),
                windowId: partOf(tab)?.id ?? null,
                space: tab.space ?? null,
                topic: tab.topic ?? null,
                saved: savedAs(tab.url),
              })),
    };
  });
};

const matches = (tab: TabRow, query: string): boolean =>
  query === "" ||
  [tab.title ?? "", tab.url, tab.deviceName].some((text) => text.toLowerCase().includes(query));

export const search = (
  groups: ReadonlyArray<DeviceGroup>,
  query: string,
): ReadonlyArray<DeviceGroup> => {
  const needle = query.trim().toLowerCase();
  return groups.map((group) => ({
    ...group,
    tabs: group.tabs.filter((tab) => matches(tab, needle)),
  }));
};

export const staleId = "stale";

export interface WindowPart {
  readonly id: string;
  readonly title: string;
  readonly labeled: boolean;
  readonly count: string;
  readonly tabs: ReadonlyArray<TabRow>;
}

export interface Section {
  readonly id: string;
  readonly kind: "device" | "stale" | "topic" | "other";
  readonly title: string;
  readonly count: string;
  readonly note: string;
  readonly banner: string | null;
  readonly tabs: ReadonlyArray<TabRow>;
  readonly windows: ReadonlyArray<WindowPart>;
}

const tabCount = (count: number, translator: Translator.Translator): string =>
  translator.t("tabs.count", { count });

const oldestFirst = (a: TabRow, b: TabRow) => (b.age.ms ?? 0) - (a.age.ms ?? 0);

const one = (
  id: string,
  tabs: ReadonlyArray<TabRow>,
  translator: Translator.Translator,
): ReadonlyArray<WindowPart> => [
  { id, title: "", labeled: false, count: tabCount(tabs.length, translator), tabs },
];

export const windowParts = (
  group: DeviceGroup,
  tabs: ReadonlyArray<TabRow>,
  translator: Translator.Translator,
): ReadonlyArray<WindowPart> => {
  const byWindow = Map.groupBy(tabs, (tab) => tab.windowId ?? "");
  const only = group.windows.find((window) => window.id === tabs[0]?.windowId);
  if (byWindow.size <= 1 && only?.space !== true) {
    return one(`${group.device.id}#${tabs[0]?.windowId ?? ""}`, tabs, translator);
  }
  let windowCount = 0;
  const known = group.windows.map((window) => ({
    ...window,
    number: window.space ? 0 : ++windowCount,
  }));
  const windowsFirst = [
    ...known.filter((window) => !window.space),
    ...known.filter((window) => window.space),
  ];
  const parts: Array<WindowPart> = [];
  for (const window of windowsFirst) {
    const rows = byWindow.get(window.id);
    if (rows === undefined) continue;
    parts.push({
      id: `${group.device.id}#${window.id}`,
      title: window.name ?? translator.t("tabs.window", { number: window.number }),
      labeled: window.space || parts.length > 0,
      count: tabCount(rows.length, translator),
      tabs: rows,
    });
  }
  const loose = byWindow.get("");
  if (loose !== undefined) {
    parts.push({
      id: `${group.device.id}#`,
      title: translator.t("tabs.otherTabs"),
      labeled: parts.length > 0,
      count: tabCount(loose.length, translator),
      tabs: loose,
    });
  }
  return parts;
};

export const sections = (
  groups: ReadonlyArray<DeviceGroup>,
  now: DateTime.Utc,
  translator: Translator.Translator,
): ReadonlyArray<Section> => {
  const stale = groups
    .flatMap((group) => group.tabs.filter((tab) => tab.age.stale))
    .toSorted(oldestFirst);
  const all: ReadonlyArray<Section> = [
    ...groups.map((group) => {
      const parts = windowParts(
        group,
        group.tabs.filter((tab) => !tab.age.stale),
        translator,
      );
      const tabs = parts.flatMap((part) => part.tabs);
      return {
        id: group.device.id as string,
        kind: "device" as const,
        title: deviceTitle(group.device, translator),
        count: tabCount(tabs.length, translator),
        note: synced(group.reportedAt, now, translator),
        banner:
          group.silentSince === null
            ? null
            : silenceBanner(group.device, group.silentSince, translator),
        tabs,
        windows: parts,
      };
    }),
    {
      id: staleId,
      kind: "stale",
      title: translator.t("tabs.stale.title"),
      count: tabCount(stale.length, translator),
      note: translator.t("tabs.stale.note", { days: staleAfterDays }),
      banner: null,
      tabs: stale,
      windows: one(staleId, stale, translator),
    },
  ];
  return all.filter((section) => section.tabs.length > 0);
};

export const olderThanDays = 14;

export const isOlder = (tab: TabRow): boolean => (tab.age.ms ?? 0) >= olderThanDays * day;

export const onlyOlder = (groups: ReadonlyArray<DeviceGroup>): ReadonlyArray<DeviceGroup> =>
  groups.map((group) => ({ ...group, tabs: group.tabs.filter(isOlder) }));

const secondLevels = new Set(["co", "com", "org", "net", "gov", "edu", "ac"]);

export const registrableDomain = (host: string): string => {
  const labels = host.split(".");
  if (labels.length <= 2) return host;
  const take =
    labels.at(-2) !== undefined && secondLevels.has(labels.at(-2)!) && labels.at(-1)!.length === 2
      ? 3
      : 2;
  return labels.slice(-take).join(".");
};

export const otherId = "topic:other";

export const topicOf = (tab: TabRow): string => tab.topic ?? registrableDomain(tab.host);

const devicesNote = (tabs: ReadonlyArray<TabRow>): string => {
  const names = [...new Set(tabs.map((tab) => tab.deviceName))];
  return names.length <= 2
    ? names.join(", ")
    : `${names.slice(0, 2).join(", ")} +${names.length - 2}`;
};

export const topicSections = (
  groups: ReadonlyArray<DeviceGroup>,
  translator: Translator.Translator,
): ReadonlyArray<Section> => {
  const tabs = groups.flatMap((group) => group.tabs);
  const byTopic = Map.groupBy(tabs, topicOf);
  const named: Array<Section> = [];
  const single: Array<TabRow> = [];
  for (const [name, rows] of byTopic) {
    if (rows.length === 1) {
      single.push(rows[0]!);
      continue;
    }
    const ordered = rows.toSorted(oldestFirst);
    named.push({
      id: `topic:${name}`,
      kind: "topic",
      title: name,
      count: tabCount(ordered.length, translator),
      note: devicesNote(ordered),
      banner: null,
      tabs: ordered,
      windows: one(`topic:${name}`, ordered, translator),
    });
  }
  named.sort((a, b) => b.tabs.length - a.tabs.length || translator.compare(a.title, b.title));
  if (single.length === 0) return named;
  const rest = single.toSorted(oldestFirst);
  return [
    ...named,
    {
      id: otherId,
      kind: "other",
      title: translator.t("tabs.other.title"),
      count: tabCount(rest.length, translator),
      note: translator.t("tabs.other.note"),
      banner: null,
      tabs: rest,
      windows: one(otherId, rest, translator),
    },
  ];
};

export const closable = (tabs: ReadonlyArray<TabRow>): ReadonlyArray<TabRow> =>
  tabs.filter((tab) => tab.controlled && !tab.silent);

export const summary = (
  groups: ReadonlyArray<DeviceGroup>,
  translator: Translator.Translator,
): string => {
  const tabs = groups.flatMap((group) => group.tabs);
  if (tabs.length === 0) return "";
  const stale = tabs.filter((tab) => tab.age.stale).length;
  return [
    translator.t("tabs.summary.open", { count: tabs.length }),
    ...(stale > 0 ? [translator.t("tabs.summary.stale", { count: stale })] : []),
  ].join(" · ");
};
