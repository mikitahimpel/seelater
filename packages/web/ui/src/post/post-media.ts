import * as MediaShape from "../media-fit/media-shape";

export interface Photo {
  readonly kind: "photo";
  readonly url: string;
  readonly fullUrl?: string | undefined;
  readonly width: number | null;
  readonly height: number | null;
}

export interface Video {
  readonly kind: "video" | "gif";
  readonly posterUrl: string;
  readonly videoUrl: string | null;
  readonly width: number | null;
  readonly height: number | null;
}

export type Media = Photo | Video;

export const maxMedia = 4;

export const ratio = (media: Media): number | undefined =>
  MediaShape.ratio(media.width, media.height);

export const boxRatio = (media: Media, compact = false): number => {
  const box = MediaShape.box(ratio(media));
  return compact ? Math.max(MediaShape.wide, box) : box;
};

const escapeAttribute = (value: string): string =>
  value
    .replaceAll("&", "&amp;")
    .replaceAll('"', "&quot;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;");

export const playerDocument = (video: Video): string =>
  video.videoUrl === null
    ? ""
    : [
        "<!doctype html>",
        '<meta name="referrer" content="no-referrer">',
        "<style>html,body{margin:0;height:100%;background:#000}video{display:block;width:100%;height:100%;object-fit:contain}</style>",
        `<video src="${escapeAttribute(video.videoUrl)}" poster="${escapeAttribute(video.posterUrl)}" controls autoplay playsinline${video.kind === "gif" ? " loop muted" : ""}></video>`,
      ].join("");
