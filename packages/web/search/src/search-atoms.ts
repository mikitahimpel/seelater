import type * as SearchGroup from "@seelater/contracts-api/search";
import type * as Link from "@seelater/contracts-domain/link";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as Effect from "effect/Effect";
import * as WebPlatform from "@seelater/web-platform/live";
import * as RecentSearches from "@seelater/web-platform/recent-searches";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Reactivity from "effect/reactivity/Reactivity";

export const debounceMillis = 300;

const search = Atom.family((query: SearchGroup.SearchQuery) =>
  ApiAtoms.query(["search", "links"], (client) => client.search.search({ query })),
);

const none = Atom.make(null);

export const results = (query: SearchGroup.SearchQuery | undefined) =>
  query === undefined ? none : search(query);

export const saved = Atom.family((url: Link.Url) =>
  ApiAtoms.query(["links"], (client) =>
    client.links
      .list({ query: { url, limit: 1 } })
      .pipe(Effect.map((page): Link.Link | null => page.items[0] ?? null)),
  ),
);

export const lookup = (url: Link.Url | undefined) => (url === undefined ? none : saved(url));

export const recentLayer: Atom.Writable<Layer.Layer<RecentSearches.RecentSearches>> = Atom.make(
  WebPlatform.layerRecentSearches,
).pipe(Atom.keepAlive);

const recentRuntime = Atom.runtime((get) => get(recentLayer));
const recentKeys = ["recent-searches"];

export const recent = recentRuntime.factory.withReactivity(recentKeys)(
  recentRuntime.atom(RecentSearches.RecentSearches.use((searches) => searches.list)),
);

export const remember = recentRuntime.fn<string>()((query) =>
  RecentSearches.RecentSearches.use((searches) => searches.add(query)).pipe(
    Reactivity.mutation(recentKeys),
  ),
);

export const forget = recentRuntime.fn<string>()((query) =>
  RecentSearches.RecentSearches.use((searches) => searches.remove(query)).pipe(
    Reactivity.mutation(recentKeys),
  ),
);

export const home = ApiAtoms.query(["links"], (client) =>
  client.links
    .list({ query: { limit: 100, sort: "recent" } })
    .pipe(Effect.map((page) => page.items)),
);

export const knownDevices = ApiAtoms.query(["devices"], (client) => client.devices.list());

export const knownSpaces = ApiAtoms.query(["links"], (client) =>
  client.links.spaces().pipe(Effect.map((answer) => answer.spaces)),
);
