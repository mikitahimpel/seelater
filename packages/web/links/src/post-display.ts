import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import type * as PostMediaItems from "@seelater/web-ui/post-media-items";
import * as DateTime from "effect/DateTime";

export const available = (link: Link.Link): Link.Post | undefined =>
  link.post?.state === "available" ? link.post : undefined;

export const isUnavailable = (link: Link.Link): boolean => link.post?.state === "unavailable";

export const unavailableTitle: Catalogs.MessageKey = "links.post.unavailable.title";
export const unavailableDescription: Catalogs.MessageKey = "links.post.unavailable.description";

export const profileUrl = (handle: string): string => `https://x.com/${handle}`;

const onImageHost = (url: string, path: string): URL | undefined => {
  if (!URL.canParse(url)) return undefined;
  const parsed = new URL(url);
  return parsed.hostname === "pbs.twimg.com" && parsed.pathname.startsWith(path)
    ? parsed
    : undefined;
};

export const avatar = (author: Link.PostAuthor): string | null => {
  if (author.avatarUrl === null) return null;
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

// "GIF" is the format's name in every language.
const mediaWords = (post: Link.Post, translator: Translator.Translator): string => {
  const [first] = post.media;
  if (first === undefined) return "";
  if (first.kind === "photo")
    return translator.t("links.post.photos", { count: post.media.length });
  return first.kind === "gif" ? "GIF" : translator.t("links.post.video");
};

export const rowText = (post: Link.Post, translator: Translator.Translator): string => {
  const text = post.text.replace(/\s+/g, " ").trim();
  return text !== "" ? text : mediaWords(post, translator);
};

const local = (date: DateTime.Utc) => DateTime.setZone(date, DateTime.zoneMakeLocal());

export const day = (date: DateTime.Utc, translator: Translator.Translator): string =>
  DateTime.format(local(date), { dateStyle: "medium", locale: translator.language });

export const moment = (date: DateTime.Utc, translator: Translator.Translator): string => {
  const time = DateTime.format(local(date), { timeStyle: "short", locale: translator.language });
  return `${time} · ${day(date, translator)}`;
};

const compact: Intl.NumberFormatOptions = { notation: "compact", maximumFractionDigits: 1 };

const counted = (
  count: number | null,
  message: Catalogs.MessageKey,
  translator: Translator.Translator,
): ReadonlyArray<string> =>
  count === null
    ? []
    : [translator.t(message, { count, shown: translator.number(count, compact) })];

export const counts = (
  post: Link.QuotedPost,
  translator: Translator.Translator,
): ReadonlyArray<string> =>
  post.counts === null
    ? []
    : [
        ...counted(post.counts.replies, "links.post.replies", translator),
        ...counted(post.counts.likes, "links.post.likes", translator),
      ];
