import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as ContentHttp from "./content-http.ts";

export interface Oembed {
  readonly title: Option.Option<string>;
  readonly authorName: Option.Option<string>;
  readonly thumbnailUrl: Option.Option<string>;
}

export const oembedUrl = (pageUrl: string): string =>
  `https://www.youtube.com/oembed?${new URLSearchParams({ url: pageUrl, format: "json" }).toString()}`;

const OembedResponse = Schema.Struct({
  title: Schema.optionalKey(Schema.String),
  author_name: Schema.optionalKey(Schema.String),
  thumbnail_url: Schema.optionalKey(Schema.String),
});

const decodeResponse = Schema.decodeUnknownOption(Schema.fromJsonString(OembedResponse));

const nonEmpty = (text: string | undefined): Option.Option<string> =>
  text === undefined || text.trim() === "" ? Option.none() : Option.some(text.trim());

export const parseOembed = (body: string): Option.Option<Oembed> =>
  decodeResponse(body).pipe(
    Option.map((response) => ({
      title: nonEmpty(response.title),
      authorName: nonEmpty(response.author_name),
      thumbnailUrl: nonEmpty(response.thumbnail_url),
    })),
  );

export const fetchYoutubeOembed = (
  pageUrl: string,
): Effect.Effect<Option.Option<Oembed>, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  ContentHttp.getText(oembedUrl(pageUrl), { accept: "application/json" }).pipe(
    Effect.map((response) => parseOembed(response.body)),
    Effect.catchIf(
      (error) => !error.isTransient,
      (error) =>
        Effect.as(
          Effect.logWarning(`YouTube oEmbed has no answer for ${pageUrl} (${error.reason})`),
          Option.none<Oembed>(),
        ),
    ),
  );
