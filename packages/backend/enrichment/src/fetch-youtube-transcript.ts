import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as ContentHttp from "./content-http.ts";
import * as ContentText from "./content-text.ts";
import * as DetectLanguage from "./detect-language.ts";
import * as HtmlText from "./html-text.ts";

const videoIdPattern = /^[A-Za-z0-9_-]{11}$/;

const youtubeHosts = new Set([
  "youtube.com",
  "www.youtube.com",
  "m.youtube.com",
  "music.youtube.com",
  "www.youtube-nocookie.com",
]);

const playlistIdPattern = /^[A-Za-z0-9_-]{10,64}$/;

export const playlistId = (url: string): Option.Option<string> => {
  if (!URL.canParse(url)) return Option.none();
  const parsed = new URL(url);
  if (!youtubeHosts.has(parsed.hostname.toLowerCase())) return Option.none();
  if (parsed.pathname.replace(/\/+$/, "") !== "/playlist") return Option.none();
  const id = parsed.searchParams.get("list");
  return id !== null && playlistIdPattern.test(id) ? Option.some(id) : Option.none();
};

export const videoId = (url: string): Option.Option<string> => {
  if (!URL.canParse(url)) return Option.none();
  const parsed = new URL(url);
  const host = parsed.hostname.toLowerCase();
  const segments = parsed.pathname.split("/").filter((segment) => segment !== "");
  let id: string | null | undefined;
  if (host === "youtu.be") {
    id = segments[0];
  } else if (youtubeHosts.has(host)) {
    if (segments[0] === "watch") id = parsed.searchParams.get("v");
    else if (["shorts", "embed", "live", "v"].includes(segments[0] ?? "")) id = segments[1];
  }
  return typeof id === "string" && videoIdPattern.test(id) ? Option.some(id) : Option.none();
};

export const watchUrl = (id: string): string => `https://www.youtube.com/watch?v=${id}&hl=en`;

const CaptionTrack = Schema.Struct({
  baseUrl: Schema.String,
  languageCode: Schema.optionalKey(Schema.String),
  kind: Schema.optionalKey(Schema.String),
});
type CaptionTrack = typeof CaptionTrack.Type;

const PlayerResponse = Schema.Struct({
  videoDetails: Schema.optionalKey(
    Schema.Struct({
      title: Schema.optionalKey(Schema.String),
      shortDescription: Schema.optionalKey(Schema.String),
    }),
  ),
  microformat: Schema.optionalKey(
    Schema.Struct({
      playerMicroformatRenderer: Schema.optionalKey(
        Schema.Struct({ defaultAudioLanguage: Schema.optionalKey(Schema.String) }),
      ),
    }),
  ),
  captions: Schema.optionalKey(
    Schema.Struct({
      playerCaptionsTracklistRenderer: Schema.optionalKey(
        Schema.Struct({ captionTracks: Schema.optionalKey(Schema.Array(CaptionTrack)) }),
      ),
    }),
  ),
});
type PlayerResponse = typeof PlayerResponse.Type;

const decodePlayerResponse = Schema.decodeUnknownOption(PlayerResponse);

export const extractJsonObject = (source: string, marker: string): Option.Option<unknown> => {
  const markerAt = source.indexOf(marker);
  if (markerAt === -1) return Option.none();
  const start = source.indexOf("{", markerAt + marker.length);
  if (start === -1) return Option.none();
  let depth = 0;
  let inString = false;
  for (let i = start; i < source.length; i++) {
    const char = source[i];
    if (inString) {
      if (char === "\\") i++;
      else if (char === '"') inString = false;
    } else if (char === '"') {
      inString = true;
    } else if (char === "{") {
      depth++;
    } else if (char === "}" && --depth === 0) {
      try {
        return Option.some(JSON.parse(source.slice(start, i + 1)));
      } catch {
        return Option.none();
      }
    }
  }
  return Option.none();
};

export const parsePlayerResponse = (html: string): Option.Option<PlayerResponse> =>
  extractJsonObject(html, "ytInitialPlayerResponse").pipe(Option.flatMap(decodePlayerResponse));

export const pickTrack = (
  tracks: ReadonlyArray<CaptionTrack>,
  language: Option.Option<string>,
): Option.Option<CaptionTrack> => {
  const rank = (track: CaptionTrack) =>
    (track.kind === "asr" ? 2 : 0) +
    (Option.isSome(language) && track.languageCode?.split("-")[0] === language.value ? 0 : 1);
  const sorted = [...tracks].sort((a, b) => rank(a) - rank(b));
  return Option.fromNullishOr(sorted[0]);
};

export const parseTimedText = (xml: string): string => {
  const cues = [...xml.matchAll(/<(text|p)\b[^>]*>([\s\S]*?)<\/\1>/gi)];
  return cues
    .map((cue) =>
      HtmlText.decodeEntities(HtmlText.decodeEntities((cue[2] ?? "").replace(/<[^>]*>/g, "")))
        .replace(/\s+/g, " ")
        .trim(),
    )
    .filter((line) => line !== "")
    .join("\n");
};

const nonEmpty = (text: string | undefined): Option.Option<string> =>
  text === undefined || text.trim() === "" ? Option.none() : Option.some(text.trim());

export interface Transcript {
  readonly title: Option.Option<string>;
  readonly description: Option.Option<string>;
  readonly language: Option.Option<string>;
  readonly text: string;
  readonly source: "transcript" | "description";
}

export const fetchYoutubeTranscript = (
  id: string,
): Effect.Effect<Transcript, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const policy = yield* ContentHttp.FetchPolicy;
    const url = watchUrl(id);
    const page = yield* ContentHttp.getText(url, {
      "accept-language": "en",
      cookie: "CONSENT=YES+1",
    });
    const player = parsePlayerResponse(page.body);
    const details = player.pipe(Option.flatMapNullishOr((p) => p.videoDetails));
    if (Option.isNone(details)) {
      return yield* new ContentHttp.ContentFetchError({ url, reason: "Blocked" });
    }
    const title = nonEmpty(details.value.title);
    const description = nonEmpty(details.value.shortDescription);
    const audioLanguage = player.pipe(
      Option.flatMapNullishOr(
        (p) => p.microformat?.playerMicroformatRenderer?.defaultAudioLanguage,
      ),
      Option.flatMap(DetectLanguage.normalizeTag),
    );
    const track = player.pipe(
      Option.flatMapNullishOr((p) => p.captions?.playerCaptionsTracklistRenderer?.captionTracks),
      Option.flatMap((tracks) => pickTrack(tracks, audioLanguage)),
    );

    const transcript = Option.isNone(track)
      ? Option.none<string>()
      : yield* ContentHttp.getText(track.value.baseUrl).pipe(
          Effect.map((response) => nonEmpty(parseTimedText(response.body))),
          Effect.catch((error) =>
            Effect.as(
              Effect.logWarning("YouTube transcript fetch failed, using the description", error),
              Option.none<string>(),
            ),
          ),
        );

    if (Option.isSome(transcript) && Option.isSome(track)) {
      const text = ContentText.truncate(transcript.value, policy.maxTextLength);
      return {
        title,
        description,
        language: Option.fromNullishOr(track.value.languageCode).pipe(
          Option.flatMap(DetectLanguage.normalizeTag),
          Option.orElse(() => DetectLanguage.detect(text)),
        ),
        text,
        source: "transcript" as const,
      };
    }
    const text = ContentText.truncate(
      Option.getOrElse(description, () => ""),
      policy.maxTextLength,
    );
    return {
      title,
      description,
      language: DetectLanguage.detect(text).pipe(Option.orElse(() => audioLanguage)),
      text,
      source: "description" as const,
    };
  });
