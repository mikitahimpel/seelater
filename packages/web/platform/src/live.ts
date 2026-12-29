import * as BrowserHttpClient from "@effect/platform-browser/BrowserHttpClient";
import * as BrowserKeyValueStore from "@effect/platform-browser/BrowserKeyValueStore";
import * as Clipboard from "@effect/platform-browser/Clipboard";
import * as IndexedDb from "@effect/platform-browser/IndexedDb";
import * as Permissions from "@effect/platform-browser/Permissions";
import type * as HttpClient from "effect/http/HttpClient";
import * as Layer from "effect/Layer";
import type * as KeyValueStore from "effect/persistence/KeyValueStore";
import * as Dismissals from "./dismissals.ts";
import * as Keyboard from "./keyboard.ts";
import * as Locale from "./locale.ts";
import * as LiveSocket from "./live-socket.ts";
import * as Network from "./network.ts";
import * as Passkeys from "./passkeys.ts";
import * as RecentSearches from "./recent-searches.ts";
import * as Share from "./share.ts";
import * as Theme from "./theme.ts";
import * as Visibility from "./visibility.ts";

export type Services =
  | KeyValueStore.KeyValueStore
  | IndexedDb.IndexedDb
  | Clipboard.Clipboard
  | Permissions.Permissions
  | HttpClient.HttpClient
  | Share.Share
  | Network.Network
  | Visibility.Visibility
  | Theme.Theme
  | Locale.Locale
  | Keyboard.Keyboard
  | RecentSearches.RecentSearches
  | Dismissals.Dismissals
  | LiveSocket.LiveSocket;

export const layerKeyValueStore: Layer.Layer<KeyValueStore.KeyValueStore> =
  BrowserKeyValueStore.layerLocalStorage;

export const layerSessionKeyValueStore: Layer.Layer<KeyValueStore.KeyValueStore> =
  BrowserKeyValueStore.layerSessionStorage;

export const layerIndexedDb: Layer.Layer<IndexedDb.IndexedDb> = IndexedDb.layerWindow;

export const layerIndexedDbKeyValueStore = (options?: {
  readonly database?: string;
}): Layer.Layer<KeyValueStore.KeyValueStore> =>
  BrowserKeyValueStore.layerIndexedDb(options).pipe(Layer.provide(layerIndexedDb));

export const layerClipboard: Layer.Layer<Clipboard.Clipboard> = Clipboard.layer;

export const layerPermissions: Layer.Layer<Permissions.Permissions> = Permissions.layer;

export const layerHttpClient: Layer.Layer<HttpClient.HttpClient> = BrowserHttpClient.layerFetch;

export const layerTheme: Layer.Layer<Theme.Theme> = Theme.layer.pipe(
  Layer.provide(layerKeyValueStore),
);

export const layerLocale: Layer.Layer<Locale.Locale> = Locale.layer.pipe(
  Layer.provide(layerKeyValueStore),
);

export const layerRecentSearches: Layer.Layer<RecentSearches.RecentSearches> =
  RecentSearches.layer.pipe(Layer.provide(layerKeyValueStore));

export const layerDismissals: Layer.Layer<Dismissals.Dismissals> = Dismissals.layer.pipe(
  Layer.provide(layerKeyValueStore),
);

export const layerNetwork: Layer.Layer<Network.Network> = Network.layer;

export const layerKeyboard: Layer.Layer<Keyboard.Keyboard> = Keyboard.layer;

export const layerVisibility: Layer.Layer<Visibility.Visibility> = Visibility.layer;

export const layerLiveSocket: Layer.Layer<LiveSocket.LiveSocket> = LiveSocket.layer;

export const layerPasskeys: Layer.Layer<Passkeys.Passkeys> = Passkeys.layer;

export const layer: Layer.Layer<Services> = Layer.mergeAll(
  layerKeyValueStore,
  layerIndexedDb,
  layerClipboard,
  layerPermissions,
  layerHttpClient,
  Share.layer,
  Network.layer,
  Visibility.layer,
  layerTheme,
  layerLocale,
  Keyboard.layer,
  layerRecentSearches,
  layerDismissals,
  LiveSocket.layer,
);
