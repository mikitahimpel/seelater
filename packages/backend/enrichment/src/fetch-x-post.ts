import * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as ContentHttp from "./content-http.ts";
import * as ContentText from "./content-text.ts";
import * as ParseXPost from "./parse-x-post.ts";
import * as XPostUrl from "@seelater/backend-links/x-post-url";

export const syndicationToken = (id: string): string =>
  ((Number(id) / 1e15) * Math.PI).toString(36).replace(/(0+|\.)/g, "");

export const syndicationUrl = (id: string): string =>
  `https://cdn.syndication.twimg.com/tweet-result?${new URLSearchParams({
    id,
    token: syndicationToken(id),
    lang: "en",
  }).toString()}`;

export const oembedUrl = (target: XPostUrl.Target): string =>
  `https://publish.twitter.com/oembed?${new URLSearchParams({
    url: `https://twitter.com/${target.handle}/status/${target.id}`,
    omit_script: "1",
    dnt: "true",
  }).toString()}`;

export const maxShortPostLength = 280;

export const maxTitleLineLength = 140;

export const isShort = (post: Link.Post): boolean =>
  !post.long && post.text.trim() !== "" && post.text.length <= maxShortPostLength;

export const title = (post: Link.Post): string => {
  const line = post.text.trim().split("\n")[0]?.trim() ?? "";
  if (line === "") return `${post.author.name} (@${post.author.handle})`;
  const cut = ContentText.truncate(line, maxTitleLineLength);
  return `${post.author.name}: ${cut}${cut.length < line.length ? "…" : ""}`;
};

const previewUrl = (url: string): string => {
  const parsed = new URL(url);
  if (parsed.hostname !== "pbs.twimg.com" || !parsed.pathname.startsWith("/media/")) return url;
  parsed.search = "?name=large";
  return parsed.href;
};

export const imageUrl = (post: Link.Post): Option.Option<string> =>
  Option.fromNullishOr(post.media[0]).pipe(
    Option.map((media) => (media.kind === "photo" ? previewUrl(media.url) : media.posterUrl)),
  );

const authorLine = (post: Link.QuotedPost): string =>
  `${post.author.name} (@${post.author.handle})`;

export const searchText = (post: Link.Post): string =>
  [
    `${authorLine(post)}:`,
    post.text,
    ...(post.quoted === null ? [] : ["", `Quoted ${authorLine(post.quoted)}:`, post.quoted.text]),
  ]
    .join("\n")
    .trim();

export const content = (
  post: Link.Post,
  language: Option.Option<string> = Option.none(),
): ContentText.ContentText => ({
  title: Option.some(title(post)),
  description: Option.none(),
  author: Option.some(`@${post.author.handle}`),
  imageUrl: imageUrl(post),
  language,
  text: searchText(post),
  source: "post",
  post,
});

export const unavailable = (target: XPostUrl.Target): ContentText.ContentText => ({
  title: Option.none(),
  description: Option.none(),
  author: target.handle === "i" ? Option.none() : Option.some(`@${target.handle}`),
  imageUrl: Option.none(),
  language: Option.none(),
  text: "",
  source: "metadata",
  post: {
    state: "unavailable",
    id: target.id,
    url: Link.Url.make(XPostUrl.postUrl(target.handle, target.id)),
  },
});

export const nothing: ContentText.ContentText = {
  title: Option.none(),
  description: Option.none(),
  author: Option.none(),
  imageUrl: Option.none(),
  language: Option.none(),
  text: "",
  source: "metadata",
};

const ask = <A>(
  url: string,
  source: string,
  parse: (body: string) => Option.Option<A>,
): Effect.Effect<Option.Option<A>, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  ContentHttp.getText(url, { accept: "application/json" }).pipe(
    Effect.map((response) => parse(response.body)),
    Effect.catchIf(
      (error) => !error.isTransient,
      (error) =>
        Effect.as(
          Effect.logWarning(`X ${source} has no answer (${error.reason} ${error.status ?? ""})`),
          Option.none<A>(),
        ),
    ),
  );

export const fetchXPost = (
  target: XPostUrl.Target,
): Effect.Effect<ContentText.ContentText, ContentHttp.ContentFetchError, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const syndicated = yield* ask(
      syndicationUrl(target.id),
      "syndication",
      ParseXPost.parseSyndication,
    );
    if (Option.isSome(syndicated)) {
      return syndicated.value._tag === "Gone"
        ? unavailable(target)
        : content(syndicated.value.post, syndicated.value.language);
    }
    const embedded = yield* ask(oembedUrl(target), "oEmbed", (body) =>
      ParseXPost.parseOembed(body, target),
    );
    return Option.match(embedded, {
      onNone: () => unavailable(target),
      onSome: (post) => content(post),
    });
  }).pipe(Effect.withSpan("fetchXPost", { attributes: { postId: target.id } }));
