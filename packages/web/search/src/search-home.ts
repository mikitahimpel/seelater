import type * as Link from "@seelater/contracts-domain/link";
import * as DateTime from "effect/DateTime";

export const topicLimit = 6;
export const savedLimit = 3;
export const rediscoverLimit = 3;
export const rediscoverAfterDays = 14;

export interface Topic {
  readonly name: string;
  readonly count: number;
}

export const topics = (
  links: ReadonlyArray<Link.Link>,
  limit = topicLimit,
): ReadonlyArray<Topic> => {
  const counts = new Map<string, number>();
  for (const link of links) {
    for (const tag of link.tags) counts.set(tag, (counts.get(tag) ?? 0) + 1);
  }
  return [...counts]
    .map(([name, count]) => ({ name, count }))
    .sort((a, b) => b.count - a.count || a.name.localeCompare(b.name))
    .slice(0, limit);
};

export const recentlySaved = (
  links: ReadonlyArray<Link.Link>,
  limit = savedLimit,
): ReadonlyArray<Link.Link> => links.filter((link) => link.status !== "done").slice(0, limit);

export const rediscover = (
  links: ReadonlyArray<Link.Link>,
  now: DateTime.Utc,
  limit = rediscoverLimit,
): ReadonlyArray<Link.Link> => {
  const cutoff = DateTime.subtract(now, { days: rediscoverAfterDays });
  return links
    .filter((link) => link.status === "seen" && DateTime.isLessThan(link.createdAt, cutoff))
    .toSorted((a, b) => DateTime.toEpochMillis(a.createdAt) - DateTime.toEpochMillis(b.createdAt))
    .slice(0, limit);
};
