import type * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import * as DateTime from "effect/DateTime";

export interface PopupLink {
  readonly id: Link.LinkId;
  readonly url: string;
  readonly title: string;
  readonly host: string;
  readonly imageUrl: string | null;
  readonly cover: Link.Cover | null;
  readonly tags: ReadonlyArray<string>;
  readonly savedAt: number;
  readonly enriched: boolean;
  readonly status: Link.LinkStatus;
  readonly post: PopupPost | null;
  readonly space: Space.Space | null;
}

export interface PostShown {
  readonly state: "available";
  readonly name: string;
  readonly handle: string;
  readonly avatarUrl: string | null;
  readonly verified: boolean;
  readonly text: string;
  readonly previewUrl: string | null;
  readonly video: boolean;
}

export interface PostUnavailable {
  readonly state: "unavailable";
}

export type PopupPost = PostShown | PostUnavailable;

export const unavailableTitle = "Post unavailable";

const mediaWords = (media: ReadonlyArray<Link.PostMedia>): string => {
  const [first] = media;
  if (first === undefined) return "";
  if (first.kind === "photo") return media.length === 1 ? "Photo" : `${media.length} photos`;
  return first.kind === "gif" ? "GIF" : "Video";
};

export const fromPost = (post: Link.LinkPost): PopupPost => {
  if (post.state === "unavailable") return { state: "unavailable" };
  const [first] = post.media;
  const text = post.text.replace(/\s+/g, " ").trim();
  return {
    state: "available",
    name: post.author.name,
    handle: post.author.handle,
    avatarUrl: post.author.avatarUrl,
    verified: post.author.verified,
    text: text !== "" ? text : mediaWords(post.media),
    previewUrl: first === undefined ? null : first.kind === "photo" ? first.url : first.posterUrl,
    video: first !== undefined && first.kind !== "photo",
  };
};

export const host = (url: string): string => {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return url;
  }
};

export const fromLink = (link: Link.Link): PopupLink => ({
  id: link.id,
  url: link.url,
  title: link.title ?? (link.post?.state === "unavailable" ? unavailableTitle : host(link.url)),
  host: host(link.url),
  imageUrl: link.imageUrl,
  cover: link.cover ?? null,
  tags: link.tags,
  savedAt: DateTime.toEpochMillis(link.createdAt),
  enriched: link.enrichedAt !== null,
  status: link.status,
  post: link.post === undefined ? null : fromPost(link.post),
  space: link.space ?? null,
});

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;

export const age = (savedAt: number, now: number): string => {
  const elapsed = Math.max(0, now - savedAt);
  if (elapsed < minute) return "now";
  if (elapsed < hour) return `${Math.floor(elapsed / minute)}m`;
  if (elapsed < day) return `${Math.floor(elapsed / hour)}h`;
  if (elapsed < 14 * day) return `${Math.floor(elapsed / day)}d`;
  if (elapsed < 365 * day) return `${Math.floor(elapsed / (7 * day))}w`;
  return `${Math.floor(elapsed / (365 * day))}y`;
};
