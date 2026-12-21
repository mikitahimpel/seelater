import * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import * as SaveAllTabs from "@seelater/ext-capture/save-all-tabs";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import type * as Storage from "@seelater/ext-platform/browser-storage";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import type * as Workspaces from "@seelater/ext-platform/browser-workspaces";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Clock from "effect/Clock";
import * as DateTime from "effect/DateTime";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as UseWithClaude from "./use-with-claude.ts";
import * as PopupLink from "./popup-link.ts";

export const recentCount = 5;

export const searchCount = 5;

export const picksFreshMillis = Duration.toMillis(Duration.hours(36));

export const catchUpFirst = Duration.seconds(3);

export const catchUpMax = Duration.seconds(30);

export const catchUpAttempts = 8;

export interface Page {
  readonly url: string | null;
  readonly title: string;
  readonly host: string;
  readonly favIconUrl: string | null;
  readonly savable: boolean;
}

export type Connection =
  | { readonly _tag: "NotPaired"; readonly rejected: boolean }
  | { readonly _tag: "Connected"; readonly deviceName: string | null; readonly webOrigin: string }
  | { readonly _tag: "Unreachable"; readonly webOrigin: string };

export interface View {
  readonly connection: Connection;
  readonly saved: PopupLink.PopupLink | null;
  readonly recent: ReadonlyArray<PopupLink.PopupLink>;
  readonly spaces: ReadonlyArray<Space.Space>;
  readonly pageSpace: Space.Space | null;
  readonly tabCount: number;
  readonly picks: number;
  readonly claudeAddress: string | null;
}

const decodeUrl = Schema.decodeUnknownOption(Link.Url);

const toPage = (tab: Tabs.Tab): Page => {
  const host = tab.url === null ? "" : PopupLink.host(tab.url);
  return {
    url: tab.url,
    title: tab.title?.trim() || host || "This page",
    host,
    favIconUrl: tab.favIconUrl,
    savable: Option.isSome(decodeUrl(tab.url)),
  };
};

export const currentPage: Effect.Effect<Page | null, never, Tabs.Tabs> = Effect.flatMap(
  Tabs.Tabs,
  (tabs) => tabs.current,
).pipe(
  Effect.map(Option.match({ onNone: () => null, onSome: toPage })),
  Effect.orElseSucceed(() => null),
);

export const webOrigin = (apiBaseUrl: URL): string => apiBaseUrl.origin;

const notPaired = (rejected: boolean): View => ({
  connection: { _tag: "NotPaired", rejected },
  saved: null,
  recent: [],
  spaces: [],
  pageSpace: null,
  tabCount: 0,
  picks: 0,
  claudeAddress: null,
});

const deviceName = Effect.gen(function* () {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const principal = yield* client.auth.me();
  if (principal.kind !== "device") return null;
  const devices = yield* client.devices.list();
  return devices.find((device) => device.id === principal.deviceId)?.name ?? null;
}).pipe(
  Effect.catch((error) =>
    error._tag === "Unauthorized" ? Effect.fail(error) : Effect.succeed(null),
  ),
);

const savedLink = Effect.gen(function* () {
  const tabs = yield* Tabs.Tabs;
  const url = Option.flatMap(
    yield* tabs.current.pipe(Effect.orElseSucceed(() => Option.none<Tabs.Tab>())),
    (tab) => decodeUrl(tab.url),
  );
  if (Option.isNone(url)) return null;
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const page = yield* client.links.list({ query: { url: url.value, limit: 1 } });
  return page.items[0] === undefined ? null : PopupLink.fromLink(page.items[0]);
});

const spaceChoices = Effect.gen(function* () {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const { spaces } = yield* client.links.spaces();
  return spaces.map(({ name, color }): Space.Space =>
    color === undefined ? { name } : { name, color },
  );
}).pipe(Effect.catch(() => Effect.succeed<ReadonlyArray<Space.Space>>([])));

const pageSpace = Effect.gen(function* () {
  const tabs = yield* Tabs.Tabs;
  const current = yield* tabs.current;
  if (Option.isNone(current)) return null;
  const space = yield* (yield* Spaces.SpaceOf).of(current.value);
  return Option.getOrNull(space);
}).pipe(Effect.orElseSucceed(() => null));

const todayPicks = Effect.gen(function* () {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const digest = yield* client.digest.latest();
  const now = yield* Clock.currentTimeMillis;
  const age = now - DateTime.toEpochMillis(digest.generatedAt);
  return age <= picksFreshMillis ? digest.highlights.length : 0;
}).pipe(Effect.catch(() => Effect.succeed(0)));

const recentLinks = Effect.gen(function* () {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const page = yield* client.links.list({ query: { sort: "recent", limit: recentCount } });
  return page.items.map(PopupLink.fromLink);
});

const withPageSpace = (
  spaces: ReadonlyArray<Space.Space>,
  here: Space.Space | null,
): ReadonlyArray<Space.Space> =>
  here === null || spaces.some((space) => space.name === here.name) ? spaces : [here, ...spaces];

export const load: Effect.Effect<
  View,
  never,
  | Tabs.Tabs
  | Storage.Storage
  | Spaces.SpaceOf
  | Workspaces.Workspaces
  | ExtensionConfig.ExtensionConfig
  | SeeLaterApiClient.SeeLaterApiClient
> = Effect.gen(function* () {
  const config = yield* (yield* ExtensionConfig.ExtensionConfig).get;
  const origin = webOrigin(config.apiBaseUrl);
  return yield* Effect.all(
    [
      deviceName,
      savedLink,
      recentLinks,
      spaceChoices,
      pageSpace,
      SaveAllTabs.count,
      todayPicks,
      UseWithClaude.address,
    ],
    {
      concurrency: "unbounded",
    },
  ).pipe(
    Effect.map(([name, saved, recent, spaces, here, tabCount, picks, claudeAddress]): View => ({
      connection: { _tag: "Connected", deviceName: name, webOrigin: origin },
      saved,
      recent,
      spaces: withPageSpace(spaces, here),
      pageSpace: here,
      tabCount,
      picks,
      claudeAddress,
    })),
    Effect.catch((error) =>
      Effect.succeed<View>(
        error._tag === "Unauthorized" || error._tag === "ConfigError"
          ? notPaired(error._tag === "Unauthorized")
          : {
              connection: { _tag: "Unreachable", webOrigin: origin },
              saved: null,
              recent: [],
              spaces: [],
              pageSpace: null,
              tabCount: 0,
              picks: 0,
              claudeAddress: null,
            },
      ),
    ),
  );
}).pipe(Effect.orElseSucceed(() => notPaired(false)));

export const catchUp = (
  links: ReadonlyArray<PopupLink.PopupLink>,
  onUpdate: (link: PopupLink.PopupLink) => void,
): Effect.Effect<void, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    let pending = links.filter((link) => !link.enriched).map((link) => link.id);
    if (pending.length === 0) return;
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    let wait = catchUpFirst;
    for (let attempt = 0; attempt < catchUpAttempts && pending.length > 0; attempt++) {
      yield* Effect.sleep(wait);
      wait = Duration.min(Duration.times(wait, 2), catchUpMax);
      const page = yield* client.links.list({ query: { ids: pending, limit: pending.length } });
      const enriched = page.items.map(PopupLink.fromLink).filter((link) => link.enriched);
      for (const link of enriched) onUpdate(link);
      pending = pending.filter((id) => !enriched.some((link) => link.id === id));
    }
  }).pipe(Effect.ignore);

export const searchStore = (
  query: string,
): Effect.Effect<ReadonlyArray<PopupLink.PopupLink>, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const { hits } = yield* client.search.search({ query: { q: query.trim() } });
    return hits.slice(0, searchCount).map((hit) => PopupLink.fromLink(hit.link));
  }).pipe(Effect.orElseSucceed(() => []));
