import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import * as MediaShape from "@seelater/web-ui/media-shape";
import * as SiteTitle from "@seelater/web-ui/site-title";
import * as DateTime from "effect/DateTime";
import * as YoutubeEmbed from "./details/youtube-embed.ts";
import * as PostDisplay from "./post-display.ts";

export const domain = (link: Link.Link): string =>
  new URL(link.canonicalUrl ?? link.url).hostname.replace(/^www\./, "");

export const image = (link: Link.Link): string | null =>
  link.imageUrl !== null && link.imageUrl !== ""
    ? link.imageUrl
    : (YoutubeEmbed.thumbnail(link.url) ??
      (link.canonicalUrl === null ? undefined : YoutubeEmbed.thumbnail(link.canonicalUrl)) ??
      null);

export const imageAspect = (link: Link.Link): number | undefined => {
  const first = PostDisplay.available(link)?.media[0];
  return first === undefined ? undefined : MediaShape.ratio(first.width, first.height);
};

export const title = (link: Link.Link, translator: Translator.Translator): string =>
  link.title ??
  (PostDisplay.isUnavailable(link) ? translator.t(PostDisplay.unavailableTitle) : link.url);

export const rowTitle = (link: Link.Link, translator: Translator.Translator): string =>
  SiteTitle.strip(title(link, translator), link.canonicalUrl ?? link.url);

export const rowSummary = (link: Link.Link, translator: Translator.Translator): string =>
  link.summary !== null && link.summary.trim() !== ""
    ? link.summary
    : PostDisplay.isUnavailable(link)
      ? translator.t(
          link.title !== null ? PostDisplay.unavailableTitle : PostDisplay.unavailableDescription,
        )
      : (link.author ?? "");

export const typeLabels: Readonly<Record<Link.LinkType, Catalogs.MessageKey>> = {
  article: "links.type.article",
  video: "links.type.video",
  tool: "links.type.tool",
  repo: "links.type.repo",
  other: "links.type.other",
};

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;

export const maxRowTags = 3;

/** The time since `date` in its largest whole unit, short: "now", "7h", "3w". */
export const age = (
  date: DateTime.Utc,
  now: DateTime.Utc,
  translator: Translator.Translator,
): string => {
  const ms = Math.max(0, DateTime.toEpochMillis(now) - DateTime.toEpochMillis(date));
  const count = (unit: number) => ({ count: Math.floor(ms / unit) });
  return ms < minute
    ? translator.t("links.age.now")
    : ms < hour
      ? translator.t("links.age.minutes", count(minute))
      : ms < day
        ? translator.t("links.age.hours", count(hour))
        : ms < 14 * day
          ? translator.t("links.age.days", count(day))
          : ms < 60 * day
            ? translator.t("links.age.weeks", count(7 * day))
            : ms < 365 * day
              ? translator.t("links.age.months", count(30 * day))
              : translator.t("links.age.years", count(365 * day));
};

export const saved = (
  date: DateTime.Utc,
  now: DateTime.Utc,
  translator: Translator.Translator,
): string =>
  DateTime.toEpochMillis(now) - DateTime.toEpochMillis(date) < minute
    ? translator.t("links.saved.justNow")
    : translator.t("links.saved.ago", { age: age(date, now, translator) });
