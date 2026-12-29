import type * as Link from "@seelater/contracts-domain/link";
import type * as Translator from "@seelater/web-i18n/translator";
import * as DateTime from "effect/DateTime";

export const dayKey = (date: DateTime.DateTime, zone: DateTime.TimeZone): string =>
  DateTime.formatIsoDate(DateTime.setZone(date, zone));

export const lastDays = (now: DateTime.Utc, zone: DateTime.TimeZone, count: number) => {
  const today = DateTime.setZone(now, zone);
  return Array.from({ length: count }, (_, i) =>
    DateTime.formatIsoDate(DateTime.subtract(today, { days: count - 1 - i })),
  );
};

export interface DayGroup {
  readonly key: string;
  readonly label: string;
  readonly links: ReadonlyArray<Link.Link>;
}

const label = (
  date: DateTime.DateTime,
  now: DateTime.Utc,
  zone: DateTime.TimeZone,
  translator: Translator.Translator,
): string => {
  const [yesterday = "", today = ""] = lastDays(now, zone, 2);
  const key = dayKey(date, zone);
  if (key === today) return translator.t("links.day.today");
  if (key === yesterday) return translator.t("links.day.yesterday");
  const zoned = DateTime.setZone(date, zone);
  return DateTime.format(zoned, {
    weekday: "short",
    month: "short",
    day: "numeric",
    ...(key.slice(0, 4) === today.slice(0, 4) ? {} : { year: "numeric" }),
    locale: translator.language,
  });
};

export const groupByDay = (
  links: ReadonlyArray<Link.Link>,
  now: DateTime.Utc,
  zone: DateTime.TimeZone,
  translator: Translator.Translator,
): ReadonlyArray<DayGroup> => {
  const groups: Array<{ key: string; label: string; links: Array<Link.Link> }> = [];
  for (const link of links) {
    const key = dayKey(link.createdAt, zone);
    const last = groups.at(-1);
    if (last?.key === key) last.links.push(link);
    else groups.push({ key, label: label(link.createdAt, now, zone, translator), links: [link] });
  }
  return groups;
};
