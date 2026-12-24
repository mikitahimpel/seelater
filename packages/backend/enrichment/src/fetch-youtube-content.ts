import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as ContentHttp from "./content-http.ts";
import * as ContentText from "./content-text.ts";
import * as FetchYoutubeOembed from "./fetch-youtube-oembed.ts";
import * as FetchYoutubeTranscript from "./fetch-youtube-transcript.ts";

export type Target =
  | { readonly _tag: "Video"; readonly id: string }
  | { readonly _tag: "Playlist"; readonly id: string };

export const target = (url: string): Option.Option<Target> =>
  FetchYoutubeTranscript.videoId(url).pipe(
    Option.map((id): Target => ({ _tag: "Video", id })),
    Option.orElse(() =>
      Option.map(FetchYoutubeTranscript.playlistId(url), (id): Target => ({
        _tag: "Playlist",
        id,
      })),
    ),
  );

export const pageUrl = (target: Target): string =>
  target._tag === "Video"
    ? `https://www.youtube.com/watch?v=${target.id}`
    : `https://www.youtube.com/playlist?list=${target.id}`;

export const thumbnailUrl = (videoId: string): string =>
  `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`;

const sharpThumbnails = ["maxresdefault", "hq720"] as const;
const sharpThumbnailSize = { width: 1280, height: 720 } as const;

export interface Thumbnail {
  readonly url: string;
  readonly size: Option.Option<{ readonly width: number; readonly height: number }>;
}

export const bestThumbnail = (
  videoId: string,
): Effect.Effect<Thumbnail, never, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    for (const name of sharpThumbnails) {
      const url = `https://i.ytimg.com/vi/${videoId}/${name}.jpg`;
      if (yield* ContentHttp.exists(url)) return { url, size: Option.some(sharpThumbnailSize) };
    }
    return { url: thumbnailUrl(videoId), size: Option.none() };
  });

const transcript = (id: string) =>
  FetchYoutubeTranscript.fetchYoutubeTranscript(id).pipe(
    Effect.map(Option.some),
    Effect.catch((error) =>
      Effect.as(
        Effect.logWarning(`YouTube watch page skipped for ${id} (${error.reason})`),
        Option.none<FetchYoutubeTranscript.Transcript>(),
      ),
    ),
  );

export const fetchYoutubeMetadata = (
  target: Target,
): Effect.Effect<ContentText.ContentText, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const page = pageUrl(target);
    const oembed = yield* FetchYoutubeOembed.fetchYoutubeOembed(page);
    const video = target._tag === "Video" ? yield* bestThumbnail(target.id) : undefined;
    return {
      title: Option.flatMap(oembed, (o) => o.title),
      description: Option.none(),
      author: Option.flatMap(oembed, (o) => o.authorName),
      imageUrl:
        video !== undefined
          ? Option.some(video.url)
          : oembed.pipe(
              Option.flatMap((o) => o.thumbnailUrl),
              Option.flatMap((thumbnail) => ContentText.resolveImageUrl(thumbnail, page)),
            ),
      ...(video !== undefined && Option.isSome(video.size) ? { imageSize: video.size } : {}),
      language: Option.none(),
      text: "",
      source: "metadata" as const,
    };
  });

export const fetchYoutubeContent = (
  target: Target,
): Effect.Effect<ContentText.ContentText, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const metadata = yield* fetchYoutubeMetadata(target);
    if (target._tag === "Playlist") return metadata;
    const watched = yield* transcript(target.id);
    const body = Option.filter(watched, (w) => w.text !== "");
    return {
      ...metadata,
      title: Option.orElse(metadata.title, () => Option.flatMap(watched, (w) => w.title)),
      description: Option.flatMap(watched, (w) => w.description),
      language: Option.flatMap(body, (w) => w.language),
      text: Option.match(body, { onNone: () => "", onSome: (w) => w.text }),
      source: Option.match(body, { onNone: () => "metadata" as const, onSome: (w) => w.source }),
    };
  });
