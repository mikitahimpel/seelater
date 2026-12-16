import * as Space from "@seelater/contracts-domain/space";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import { type BrowserError, tryCall } from "./browser-error.ts";
import * as Tabs from "./browser-tabs.ts";
import * as Workspaces from "./browser-workspaces.ts";

export interface TabGroup {
  readonly id: number;
  readonly title: string | null;
  readonly color: string | null;
}

export interface Container {
  readonly id: string;
  readonly name: string;
  readonly color: string | null;
}

export type GroupTarget =
  | { readonly _tag: "Existing"; readonly groupId: number }
  | { readonly _tag: "New"; readonly space: Space.Space };

export class TabGroups extends Context.Service<
  TabGroups,
  {
    readonly get: (ids: ReadonlyArray<number>) => Effect.Effect<ReadonlyArray<TabGroup>>;
    readonly available: boolean;
    readonly findByName: (name: string) => Effect.Effect<Option.Option<TabGroup>>;
    readonly openIn: (url: string, target: GroupTarget) => Effect.Effect<void, BrowserError>;
  }
>()("@seelater/ext-platform/TabGroups") {}

export class Containers extends Context.Service<
  Containers,
  {
    readonly get: (ids: ReadonlyArray<string>) => Effect.Effect<ReadonlyArray<Container>>;
  }
>()("@seelater/ext-platform/Containers") {}

export class OpenInSpace extends Context.Service<
  OpenInSpace,
  {
    readonly open: (url: string, space: Space.Space | null) => Effect.Effect<void, BrowserError>;
  }
>()("@seelater/ext-platform/OpenInSpace") {}

export class SpaceOf extends Context.Service<
  SpaceOf,
  {
    readonly spaces: (
      tabs: ReadonlyArray<Tabs.Tab>,
    ) => Effect.Effect<ReadonlyMap<number, Space.Space>>;
    readonly of: (tab: Tabs.Tab) => Effect.Effect<Option.Option<Space.Space>>;
  }
>()("@seelater/ext-platform/SpaceOf") {}

export interface ShownWorkspace {
  readonly name: string;
  readonly tabIds: ReadonlySet<number>;
}

const decodeName = Schema.decodeUnknownOption(Space.SpaceName);
const isColor = Schema.is(Space.SpaceColor);

export const toSpace = (name: string | null, color: string | null): Option.Option<Space.Space> =>
  Option.map(decodeName(name ?? ""), (spaceName) =>
    isColor(color) ? { name: spaceName, color } : { name: spaceName },
  );

const containerColors: Readonly<Record<string, string>> = { turquoise: "cyan" };

const containerColor = (color: string | null): string | null =>
  color === null ? null : (containerColors[color] ?? color);

export const resolve = (
  tab: Tabs.Tab,
  workspace: Option.Option<ShownWorkspace>,
  groups: ReadonlyMap<number, TabGroup>,
  containers: ReadonlyMap<string, Container>,
): Option.Option<Space.Space> => {
  const inWorkspace = Option.filter(workspace, (shown) => shown.tabIds.has(tab.id));
  if (Option.isSome(inWorkspace)) return toSpace(inWorkspace.value.name, null);
  const group = tab.groupId === null ? undefined : groups.get(tab.groupId);
  if (group !== undefined) return toSpace(group.title, group.color);
  const container = tab.containerId === null ? undefined : containers.get(tab.containerId);
  if (container === undefined) return Option.none();
  return toSpace(container.name, containerColor(container.color));
};

const distinct = <A>(tabs: ReadonlyArray<Tabs.Tab>, pick: (tab: Tabs.Tab) => A | null) => [
  ...new Set(
    tabs.flatMap((tab) => {
      const value = pick(tab);
      return value === null ? [] : [value];
    }),
  ),
];

export const layer: Layer.Layer<SpaceOf, never, Workspaces.Workspaces | TabGroups | Containers> =
  Layer.effect(
    SpaceOf,
    Effect.gen(function* () {
      const workspaces = yield* Workspaces.Workspaces;
      const tabGroups = yield* TabGroups;
      const browserContainers = yield* Containers;

      const shownWorkspace = Effect.gen(function* () {
        const current = yield* workspaces.current;
        if (Option.isNone(current)) return Option.none<ShownWorkspace>();
        const tabIds = new Set(yield* workspaces.tabIds(current.value));
        return Option.some({ name: current.value.name, tabIds });
      });

      const spaces = Effect.fnUntraced(function* (tabs: ReadonlyArray<Tabs.Tab>) {
        const workspace = yield* shownWorkspace;
        const groupIds = distinct(tabs, (tab) => tab.groupId);
        const groups = new Map((yield* tabGroups.get(groupIds)).map((group) => [group.id, group]));
        const containerIds = distinct(tabs, (tab) => tab.containerId);
        const found = yield* browserContainers.get(containerIds);
        const containers = new Map(found.map((container) => [container.id, container]));
        const byTab = new Map<number, Space.Space>();
        for (const tab of tabs) {
          const space = resolve(tab, workspace, groups, containers);
          if (Option.isSome(space)) byTab.set(tab.id, space.value);
        }
        return byTab;
      });

      return SpaceOf.of({
        spaces,
        of: (tab) =>
          Effect.map(spaces([tab]), (byTab) => Option.fromUndefinedOr(byTab.get(tab.id))),
      });
    }),
  );

export const layerOpenInSpace: Layer.Layer<OpenInSpace, never, Tabs.Tabs | TabGroups> =
  Layer.effect(
    OpenInSpace,
    Effect.gen(function* () {
      const tabs = yield* Tabs.Tabs;
      const tabGroups = yield* TabGroups;
      const open = Effect.fnUntraced(function* (url: string, space: Space.Space | null) {
        if (space === null || !tabGroups.available) return yield* tabs.open(url);
        const existing = yield* tabGroups.findByName(space.name);
        const target: GroupTarget = Option.match(existing, {
          onSome: (group) => ({ _tag: "Existing", groupId: group.id }),
          onNone: () => ({ _tag: "New", space }),
        });
        yield* tabGroups.openIn(url, target);
      });
      return OpenInSpace.of({ open });
    }),
  );

const browserTabGroups = (): typeof browser.tabGroups | undefined =>
  typeof browser === "object" && "tabGroups" in browser ? browser.tabGroups : undefined;

const browserGroupTabs = (): typeof browser.tabs.group | undefined =>
  typeof browser === "object" && "group" in browser.tabs ? browser.tabs.group : undefined;

const sameName = (a: string, b: string): boolean =>
  a.trim().toLowerCase() === b.trim().toLowerCase();

export const layerTabGroups: Layer.Layer<TabGroups> = Layer.succeed(TabGroups)({
  available: browserTabGroups() !== undefined && browserGroupTabs() !== undefined,
  findByName: (name) => {
    const api = browserTabGroups();
    if (api === undefined) return Effect.succeedNone;
    return tryCall("tabGroups.query", () =>
      api.query({ windowId: browser.windows.WINDOW_ID_CURRENT }),
    ).pipe(
      Effect.map((groups) => groups.find((group) => sameName(group.title ?? "", name))),
      Effect.map((group) =>
        group === undefined
          ? Option.none<TabGroup>()
          : Option.some({ id: group.id, title: group.title ?? null, color: group.color ?? null }),
      ),
      Effect.orElseSucceed(() => Option.none<TabGroup>()),
    );
  },
  openIn: (url, target) =>
    Effect.gen(function* () {
      const tabGroups = browserTabGroups();
      const group = browserGroupTabs();
      const tab = yield* tryCall("tabs.create", () => browser.tabs.create({ url, active: true }));
      if (tabGroups === undefined || group === undefined || tab.id === undefined) return;
      const tabId = tab.id;
      if (target._tag === "Existing") {
        yield* tryCall("tabs.group", () => group({ tabIds: tabId, groupId: target.groupId }));
        return;
      }
      const groupId = yield* tryCall("tabs.group", () => group({ tabIds: tabId }));
      const { name, color } = target.space;
      yield* tryCall("tabGroups.update", () =>
        tabGroups.update(groupId, color === undefined ? { title: name } : { title: name, color }),
      );
    }),
  get: (ids) => {
    const api = browserTabGroups();
    if (api === undefined || ids.length === 0) return Effect.succeed([]);
    return Effect.forEach(ids, (id) =>
      tryCall("tabGroups.get", () => api.get(id)).pipe(
        Effect.map((group) => [
          { id: group.id, title: group.title ?? null, color: group.color ?? null },
        ]),
        Effect.orElseSucceed(() => []),
      ),
    ).pipe(Effect.map((found) => found.flat()));
  },
});

const browserContainers = (): typeof browser.contextualIdentities | undefined =>
  typeof browser === "object" && "contextualIdentities" in browser
    ? browser.contextualIdentities
    : undefined;

export const layerContainers: Layer.Layer<Containers> = Layer.succeed(Containers)({
  get: (ids) => {
    const api = browserContainers();
    if (api === undefined || ids.length === 0) return Effect.succeed([]);
    return Effect.forEach(ids, (id) =>
      tryCall("contextualIdentities.get", () => api.get(id)).pipe(
        Effect.map((container) => [
          { id: container.cookieStoreId, name: container.name, color: container.color ?? null },
        ]),
        Effect.orElseSucceed(() => []),
      ),
    ).pipe(Effect.map((found) => found.flat()));
  },
});
