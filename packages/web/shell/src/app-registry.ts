import * as LiveLinks from "@stash/web-api-client/live-links";
import * as StashApiClient from "@stash/web-api-client/stash-api-client";
import * as InboxShortcuts from "@stash/web-links/inbox-shortcuts";
import type * as Keyboard from "@stash/web-platform/keyboard";
import type * as LiveSocket from "@stash/web-platform/live-socket";
import * as WebPlatform from "@stash/web-platform/live";
import type * as Network from "@stash/web-platform/network";
import type * as RecentSearches from "@stash/web-platform/recent-searches";
import * as SearchAtoms from "@stash/web-search/search-atoms";
import type * as Theme from "@stash/web-platform/theme";
import type * as Visibility from "@stash/web-platform/visibility";
import type * as HttpClient from "effect/http/HttpClient";
import * as Layer from "effect/Layer";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as AppNetwork from "./app-network.ts";
import * as AppShortcuts from "./app-shortcuts.ts";
import * as ThemeAtoms from "@stash/web-settings/theme-atoms";

export interface Layers {
  readonly transport?: Layer.Layer<HttpClient.HttpClient>;
  readonly theme?: Layer.Layer<Theme.Theme>;
  readonly network?: Layer.Layer<Network.Network>;
  readonly keyboard?: Layer.Layer<Keyboard.Keyboard>;
  readonly recentSearches?: Layer.Layer<RecentSearches.RecentSearches>;
  readonly live?: Layer.Layer<LiveSocket.LiveSocket | Visibility.Visibility>;
}

export const make = (layers: Layers = {}): AtomRegistry.AtomRegistry =>
  AtomRegistry.make({
    initialValues: [
      [StashApiClient.transport, layers.transport ?? WebPlatform.layerHttpClient],
      [ThemeAtoms.layer, layers.theme ?? WebPlatform.layerTheme],
      [AppNetwork.layer, layers.network ?? WebPlatform.layerNetwork],
      [AppShortcuts.layer, layers.keyboard ?? WebPlatform.layerKeyboard],
      [InboxShortcuts.keyboard, layers.keyboard ?? WebPlatform.layerKeyboard],
      [SearchAtoms.recentLayer, layers.recentSearches ?? WebPlatform.layerRecentSearches],
      [
        LiveLinks.layer,
        layers.live ?? Layer.mergeAll(WebPlatform.layerLiveSocket, WebPlatform.layerVisibility),
      ],
    ],
  });
