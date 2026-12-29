import type * as Link from "@seelater/contracts-domain/link";
import type * as Translator from "@seelater/web-i18n/translator";
import * as DateTime from "effect/DateTime";

// Days are keyed YYYY-MM-DD in the viewer's zone. One formatter per zone does it: moving a
// DateTime into a named zone works the offset out through Intl on every call, which a list of a
// few hundred links pays for on each visit of the Inbox.
const isoDayFormats = new Map<string, Intl.DateTimeFormat>();

const isoDayFormat = (zone: DateTime.TimeZone): Intl.DateTimeFormat => {
  const timeZone = DateTime.zoneToString(zone);
  const known = isoDayFormats.get(timeZone);
  if (known !== undefined) return known;
  // en-CA writes a date as YYYY-MM-DD.
  const made = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
  isoDayFormats.set(timeZone, made);
  return made;
};

export const dayKey = (date: DateTime.DateTime, zone: DateTime.TimeZone): string =>
  isoDayFormat(zone).format(DateTime.toEpochMillis(date));

// Calendar arithmetic on the key itself, so a daylight-saving change never skips or repeats a day.
const shiftDay = (key: string, days: number): string => {
  const [year = 0, month = 1, day = 1] = key.split("-").map(Number);
  return new Date(Date.UTC(year, month - 1, day + days)).toISOString().slice(0, 10);
};

export const lastDays = (now: DateTime.Utc, zone: DateTime.TimeZone, count: number) => {
  const today = dayKey(now, zone);
  return Array.from({ length: count }, (_, i) => shiftDay(today, i - (count - 1)));
};

export interface DayGroup {
  readonly key: string;
  readonly label: string;
  readonly links: ReadonlyArray<Link.Link>;
}

interface Labels {
  readonly today: string;
  readonly yesterday: string;
  readonly timeZone: string;
  readonly translator: Translator.Translator;
}

const label = (date: DateTime.DateTime, key: string, labels: Labels): string => {
  if (key === labels.today) return labels.translator.t("links.day.today");
  if (key === labels.yesterday) return labels.translator.t("links.day.yesterday");
  return labels.translator.date(DateTime.toEpochMillis(date), {
    weekday: "short",
    month: "short",
    day: "numeric",
    ...(key.slice(0, 4) === labels.today.slice(0, 4) ? {} : { year: "numeric" }),
    timeZone: labels.timeZone,
  });
};

export const groupByDay = (
  links: ReadonlyArray<Link.Link>,
  now: DateTime.Utc,
  zone: DateTime.TimeZone,
  translator: Translator.Translator,
): ReadonlyArray<DayGroup> => {
  const [yesterday = "", today = ""] = lastDays(now, zone, 2);
  const labels: Labels = { today, yesterday, timeZone: DateTime.zoneToString(zone), translator };
  const groups: Array<{ key: string; label: string; links: Array<Link.Link> }> = [];
  for (const link of links) {
    const key = dayKey(link.createdAt, zone);
    const last = groups.at(-1);
    if (last?.key === key) last.links.push(link);
    else groups.push({ key, label: label(link.createdAt, key, labels), links: [link] });
  }
  return groups;
};
