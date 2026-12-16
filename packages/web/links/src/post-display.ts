import type * as Link from "@seelater/contracts-domain/link";
import type * as PostMediaItems from "@seelater/web-ui/post-media-items";
import * as DateTime from "effect/DateTime";

export const available = (link: Link.Link): Link.Post | undefined =>
  link.post?.state === "available" ? link.post : undefined;

export const isUnavailable = (link: Link.Link): boolean => link.post?.state === "unavailable";

export const unavailableTitle = "Post unavailable";
export const unavailableDescription =
  "It was deleted or made private, or X gave no answer. The link is kept.";

export const profileUrl = (handle: string): string => `https://x.com/${handle}`;

const onImageHost = (url: string, path: string): URL | undefined => {
  if (!URL.canParse(url)) return undefined;
  const parsed = new URL(url);
  return parsed.hostname === "pbs.twimg.com" && parsed.pathname.startsWith(path)
    ? parsed
    : undefined;
};

export const avatar = (
  author: Link.PostAuthor,
  size: "small" | "large" = "small",
): string | null => {
  if (author.avatarUrl === null || size === "small") return author.avatarUrl;
  const parsed = onImageHost(author.avatarUrl, "/profile_images/");
  if (parsed === undefined) return author.avatarUrl;
  parsed.pathname = parsed.pathname.replace(/_normal(\.[a-z0-9]+)?$/i, "_200x200$1");
  return parsed.href;
};

const rendition = (url: string, name: "medium" | "large"): string => {
  const parsed = onImageHost(url, "/media/");
  if (parsed === undefined) return url;
  parsed.search = `?name=${name}`;
  return parsed.href;
};

export const media = (post: Link.QuotedPost): ReadonlyArray<PostMediaItems.Media> =>
  post.media.map((item) =>
    item.kind === "photo"
      ? {
          kind: "photo",
          url: rendition(item.url, "medium"),
          fullUrl: rendition(item.url, "large"),
          width: item.width,
          height: item.height,
        }
      : item,
  );

export const startsWithVideo = (post: Link.Post): boolean =>
  post.media[0] !== undefined && post.media[0].kind !== "photo";

const mediaWords = (post: Link.Post): string => {
  const [first] = post.media;
  if (first === undefined) return "";
  if (first.kind === "photo")
    return post.media.length === 1 ? "Photo" : `${post.media.length} photos`;
  return first.kind === "gif" ? "GIF" : "Video";
};

export const rowText = (post: Link.Post): string => {
  const text = post.text.replace(/\s+/g, " ").trim();
  return text !== "" ? text : mediaWords(post);
};

const local = (date: DateTime.Utc) => DateTime.setZone(date, DateTime.zoneMakeLocal());

export const day = (date: DateTime.Utc): string =>
  DateTime.format(local(date), { dateStyle: "medium", locale: "en" });

export const moment = (date: DateTime.Utc): string =>
  `${DateTime.format(local(date), { timeStyle: "short", locale: "en" })} · ${day(date)}`;

const compact = new Intl.NumberFormat("en", { notation: "compact", maximumFractionDigits: 1 });

const counted = (count: number | null, one: string, many: string): ReadonlyArray<string> =>
  count === null ? [] : [`${compact.format(count)} ${count === 1 ? one : many}`];

export const counts = (post: Link.QuotedPost): ReadonlyArray<string> =>
  post.counts === null
    ? []
    : [
        ...counted(post.counts.replies, "reply", "replies"),
        ...counted(post.counts.likes, "like", "likes"),
      ];
