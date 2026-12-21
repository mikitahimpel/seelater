import type * as Space from "@seelater/contracts-domain/space";
import * as DeviceMode from "@seelater/ext-device-commands/device-mode";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as ExtensionPages from "@seelater/ext-platform/extension-pages";
import * as UseWithClaude from "./use-with-claude.ts";
import * as Clock from "effect/Clock";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";

const thenClose = <R>(effect: Effect.Effect<void, unknown, R>) =>
  effect.pipe(
    Effect.ignore({ log: "Warn" }),
    Effect.andThen(Effect.flatMap(ExtensionPages.ExtensionPages, (pages) => pages.closeCurrent)),
  );

const isAt = (origin: string) => (tab: Tabs.Tab) =>
  tab.url !== null && (tab.url === origin || tab.url.startsWith(`${origin}/`));

export const openSeeLater = (webOrigin: string) =>
  thenClose(
    Effect.gen(function* () {
      const tabs = yield* Tabs.Tabs;
      const here = yield* tabs.query({ currentWindow: true });
      const open = here.find(isAt(webOrigin)) ?? (yield* tabs.query()).find(isAt(webOrigin));
      yield* open === undefined ? tabs.open(`${webOrigin}/`) : tabs.focus(open.id);
    }),
  );

export const openToday = (webOrigin: string) =>
  thenClose(Effect.flatMap(Tabs.Tabs, (tabs) => tabs.open(`${webOrigin}/today`)));

export const openGuide = (webOrigin: string) =>
  thenClose(
    Effect.flatMap(Tabs.Tabs, (tabs) => tabs.open(`${webOrigin}${UseWithClaude.guidePath}`)),
  );

export const searchUrl = (webOrigin: string, query: string): string =>
  `${webOrigin}/search?q=${encodeURIComponent(query.trim())}`;

export const search = (webOrigin: string, query: string) =>
  query.trim() === ""
    ? openSeeLater(webOrigin)
    : thenClose(Effect.flatMap(Tabs.Tabs, (tabs) => tabs.open(searchUrl(webOrigin, query))));

export const openLink = (url: string, space: Space.Space | null = null) =>
  thenClose(
    Effect.gen(function* () {
      const mode = yield* DeviceMode.stored;
      if (mode === "control") return yield* (yield* Spaces.OpenInSpace).open(url, space);
      return yield* (yield* Tabs.Tabs).open(url);
    }),
  );

export const connectRequestKey = "stash/popup/connect-request";

export const connectRequestMillis = 60_000;

export const connect = thenClose(
  Effect.gen(function* () {
    const storage = yield* Storage.Storage;
    yield* storage.set(connectRequestKey, yield* Clock.currentTimeMillis);
    yield* (yield* ExtensionPages.ExtensionPages).openOptions;
  }),
);

export const takeConnectRequest: Effect.Effect<boolean, never, Storage.Storage> = Effect.gen(
  function* () {
    const storage = yield* Storage.Storage;
    const asked = yield* storage.get(connectRequestKey);
    if (Option.isNone(asked)) return false;
    yield* storage.remove(connectRequestKey);
    const at = asked.value;
    const now = yield* Clock.currentTimeMillis;
    return typeof at === "number" && now - at >= 0 && now - at < connectRequestMillis;
  },
).pipe(Effect.orElseSucceed(() => false));
