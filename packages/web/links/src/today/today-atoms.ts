import type * as Digest from "@seelater/contracts-domain/digest";
import * as Link from "@seelater/contracts-domain/link";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as Effect from "effect/Effect";
import * as Atom from "effect/reactivity/Atom";
import * as TodayView from "./today-view.ts";

export const digest = ApiAtoms.query(["digest"], (client) =>
  client.digest.latest().pipe(
    Effect.map((latest): Digest.Digest | null => latest),
    Effect.catchTag("NotFound", () => Effect.succeed<Digest.Digest | null>(null)),
  ),
);

export const pickIds = (latest: Digest.Digest): ReadonlyArray<Link.LinkId> =>
  latest.highlights.slice(0, TodayView.maxPicks).map((highlight) => highlight.linkId);

export const picks = Atom.family((key: string) => {
  const ids = key.split(",").map((id) => Link.LinkId.make(id));
  return ApiAtoms.query(["links"], (client) =>
    client.links
      .list({ query: { ids, limit: TodayView.maxPicks } })
      .pipe(Effect.map((page) => TodayView.orderPicks(ids, page.items))),
  );
});

export const picksOf = (ids: ReadonlyArray<Link.LinkId>) =>
  ids.length === 0 ? undefined : picks(ids.join(","));
