import * as LinksGroup from "@seelater/contracts-api/links";
import type * as Link from "@seelater/contracts-domain/link";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as LinkDays from "./link-days.ts";

export const days = 30;

export interface Day {
  readonly key: string;
  readonly saved: number;
  readonly read: number;
  readonly unread: number;
}

export interface History {
  readonly days: ReadonlyArray<Day>;
  readonly saved: number;
  readonly read: number;
  readonly unread: number;
}

const isRead = (status: Link.LinkStatus) => status === "seen" || status === "done";

export const summary = (history: History): string =>
  `${history.saved} saved · ${history.read} read · ${history.unread} unread · last ${days} days`;

export const headline = (history: History): string =>
  `${history.unread} unread · ${history.saved} saved in ${days} days`;

export const history = (
  links: ReadonlyArray<Link.Link>,
  now: DateTime.Utc,
  zone: DateTime.TimeZone,
): History => {
  const counts = new Map(
    LinkDays.lastDays(now, zone, days).map((key) => [key, { key, saved: 0, read: 0, unread: 0 }]),
  );
  for (const link of links) {
    const day = counts.get(LinkDays.dayKey(link.createdAt, zone));
    if (day === undefined) continue;
    day.saved += 1;
    if (isRead(link.status)) day.read += 1;
    if (link.status === "new") day.unread += 1;
  }
  const all = [...counts.values()];
  const total = (field: "saved" | "read" | "unread") =>
    all.reduce((sum, day) => sum + day[field], 0);
  return { days: all, saved: total("saved"), read: total("read"), unread: total("unread") };
};

export const maxPages = 20;

export const savedSince = (client: ApiAtoms.Client, since: DateTime.Utc, pageSize: number) =>
  Effect.gen(function* () {
    const links: Array<Link.Link> = [];
    let cursor: string | undefined;
    for (let page = 0; page < maxPages; page++) {
      const query: LinksGroup.ListLinksQuery = {
        sort: "recent",
        limit: pageSize,
        ...(cursor === undefined ? {} : { cursor }),
      };
      const result = yield* client.links.list({ query });
      links.push(...result.items.filter((link) => !DateTime.isLessThan(link.createdAt, since)));
      const last = result.items.at(-1);
      if (result.nextCursor === null || last === undefined) break;
      if (DateTime.isLessThan(last.createdAt, since)) break;
      cursor = result.nextCursor;
    }
    return links as ReadonlyArray<Link.Link>;
  });

export const recent = ApiAtoms.query(["links"], (client) =>
  Effect.gen(function* () {
    const now = yield* DateTime.now;
    const links = yield* savedSince(
      client,
      DateTime.subtract(now, { days: days + 1 }),
      LinksGroup.maxPageSize,
    );
    return { links, now };
  }),
);
