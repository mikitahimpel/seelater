import type * as Link from "@seelater/contracts-domain/link";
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

export const title = (link: Link.Link): string =>
  link.title ?? (PostDisplay.isUnavailable(link) ? PostDisplay.unavailableTitle : link.url);

export const rowTitle = (link: Link.Link): string =>
  SiteTitle.strip(title(link), link.canonicalUrl ?? link.url);

export const rowSummary = (link: Link.Link): string =>
  link.summary !== null && link.summary.trim() !== ""
    ? link.summary
    : PostDisplay.isUnavailable(link)
      ? link.title !== null
        ? PostDisplay.unavailableTitle
        : PostDisplay.unavailableDescription
      : (link.author ?? "");

export const typeLabels: Readonly<Record<Link.LinkType, string>> = {
  article: "Article",
  video: "Video",
  tool: "Tool",
  repo: "Repo",
  other: "Other",
};

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;

export const maxRowTags = 3;

export const age = (date: DateTime.Utc, now: DateTime.Utc): string => {
  const ms = Math.max(0, DateTime.toEpochMillis(now) - DateTime.toEpochMillis(date));
  return ms < minute
    ? "now"
    : ms < hour
      ? `${Math.floor(ms / minute)}m`
      : ms < day
        ? `${Math.floor(ms / hour)}h`
        : ms < 14 * day
          ? `${Math.floor(ms / day)}d`
          : ms < 60 * day
            ? `${Math.floor(ms / (7 * day))}w`
            : ms < 365 * day
              ? `${Math.floor(ms / (30 * day))}mo`
              : `${Math.floor(ms / (365 * day))}y`;
};
