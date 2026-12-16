import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import type * as ContentHttp from "./content-http.ts";
import type * as ContentText from "./content-text.ts";
import * as FetchPageText from "./fetch-page-text.ts";
import * as FetchXPost from "./fetch-x-post.ts";
import * as FetchYoutubeContent from "./fetch-youtube-content.ts";
import * as XPostUrl from "@seelater/backend-links/x-post-url";

type Fetched = Effect.Effect<
  ContentText.ContentText,
  ContentHttp.ContentFetchError,
  HttpClient.HttpClient
>;

const fetchX = (url: string): Fetched =>
  Option.match(XPostUrl.target(url), {
    onNone: () => Effect.succeed(FetchXPost.nothing),
    onSome: FetchXPost.fetchXPost,
  });

export const fetchContent = (url: string): Fetched =>
  XPostUrl.isXHost(url)
    ? fetchX(url)
    : Option.match(FetchYoutubeContent.target(url), {
        onNone: () => FetchPageText.fetchPageText(url),
        onSome: FetchYoutubeContent.fetchYoutubeContent,
      });

export const fetchMetadata = (url: string): Fetched =>
  XPostUrl.isXHost(url)
    ? fetchX(url)
    : Option.match(FetchYoutubeContent.target(url), {
        onNone: () => FetchPageText.fetchPageText(url),
        onSome: FetchYoutubeContent.fetchYoutubeMetadata,
      });

export const withoutFetch = (url: string): Option.Option<ContentText.ContentText> =>
  XPostUrl.target(url).pipe(
    Option.map(FetchXPost.unavailable),
    Option.orElse(() =>
      FetchYoutubeContent.target(url).pipe(
        Option.filter((target) => target._tag === "Video"),
        Option.map((target) => ({
          title: Option.none(),
          description: Option.none(),
          author: Option.none(),
          imageUrl: Option.some(FetchYoutubeContent.thumbnailUrl(target.id)),
          language: Option.none(),
          text: "",
          source: "metadata" as const,
        })),
      ),
    ),
  );
