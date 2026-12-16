import * as LinksRepo from "@seelater/backend-links/links-repo";
import type * as Digest from "@seelater/contracts-domain/digest";
import type * as Link from "@seelater/contracts-domain/link";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as DigestsRepo from "./digests-repo.ts";

export const periodDays = 7;
export const topTagsLimit = 10;
export const highlightsLimit = 5;
const pageSize = 100;

export const currentPeriod = Effect.map(DateTime.now, (now) => {
  const end = DateTime.startOf(now, "day");
  return { start: DateTime.subtract(end, { days: periodDays }), end };
});

const linksCreatedIn = Effect.fn("linksCreatedIn")(function* (
  start: DateTime.Utc,
  end: DateTime.Utc,
) {
  const repo = yield* LinksRepo.LinksRepo;
  const links: Array<Link.Link> = [];
  let after: LinksRepo.ListPosition | undefined;
  while (true) {
    const page = yield* repo.list(
      after === undefined ? { limit: pageSize } : { after, limit: pageSize },
    );
    for (const { link } of page) {
      if (DateTime.isLessThan(link.createdAt, start)) return links;
      if (DateTime.isLessThan(link.createdAt, end)) links.push(link);
    }
    const last = page.at(-1);
    if (last === undefined || page.length < pageSize) return links;
    after = last.position;
  }
});

const countBy = <K extends string>(keys: ReadonlyArray<K>): Array<{ key: K; count: number }> => {
  const counts = new Map<K, number>();
  for (const key of keys) counts.set(key, (counts.get(key) ?? 0) + 1);
  return [...counts]
    .map(([key, count]) => ({ key, count }))
    .sort((a, b) => b.count - a.count || a.key.localeCompare(b.key));
};

const highlightRank = (link: Link.Link) =>
  (link.status === "new" ? 0 : 2) + (link.summary === null ? 1 : 0);

export const summarize = (
  links: ReadonlyArray<Link.Link>,
  period: { readonly start: DateTime.Utc; readonly end: DateTime.Utc },
  generatedAt: DateTime.Utc,
): Digest.Digest => {
  const byStatus = (status: Link.LinkStatus) =>
    links.filter((link) => link.status === status).length;
  return {
    periodStart: period.start,
    periodEnd: period.end,
    generatedAt,
    totals: {
      saved: links.length,
      seen: byStatus("seen"),
      done: byStatus("done"),
    },
    topTags: countBy(links.flatMap((link) => link.tags))
      .slice(0, topTagsLimit)
      .map(({ key, count }) => ({ name: key, count })),
    topTypes: countBy(links.flatMap((link) => (link.type === null ? [] : [link.type]))).map(
      ({ key, count }) => ({ type: key, count }),
    ),
    highlights: links
      .filter((link) => link.status !== "done")
      .toSorted((a, b) => highlightRank(a) - highlightRank(b))
      .slice(0, highlightsLimit)
      .map((link) => ({
        linkId: link.id,
        url: link.url,
        title: link.title,
        summary: link.summary,
        cover: link.cover ?? null,
      })),
  };
};

export const buildWeeklyDigest = Effect.fn("buildWeeklyDigest")(function* () {
  const period = yield* currentPeriod;
  const links = yield* linksCreatedIn(period.start, period.end);
  const digest = summarize(links, period, yield* DateTime.now);
  const repo = yield* DigestsRepo.DigestsRepo;
  yield* repo.save(digest);
  return digest;
});
