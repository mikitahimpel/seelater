import type * as LinksRepo from "@seelater/backend-links/links-repo";
import * as PublishLinkEvent from "@seelater/backend-links/publish-link-event";
import type * as Ai from "@seelater/backend-platform/ai";
import type * as Blobs from "@seelater/backend-platform/blobs";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as LinkEvents from "@seelater/backend-platform/link-events";
import type * as Vectors from "@seelater/backend-platform/vectors";
import * as Link from "@seelater/contracts-domain/link";
import type * as LanguageModel from "effect/ai/LanguageModel";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as ClassifyLink from "./classify-link.ts";
import type * as ContentHttp from "./content-http.ts";
import * as ContentText from "./content-text.ts";
import * as AiQuota from "@seelater/backend-users/ai-quota";
import * as Security from "@seelater/contracts-api/security";
import * as EmbedLink from "./embed-link.ts";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as EnrichmentRepo from "./enrichment-repo.ts";
import * as FetchContent from "./fetch-content.ts";
import * as FetchXPost from "./fetch-x-post.ts";
import * as JunkFilter from "./junk-filter.ts";
import * as StoreText from "./store-text.ts";
import * as XPostUrl from "@seelater/backend-links/x-post-url";

export const maxSearchTextLength = 20_000;

export const maxTitleLength = 1_000;

export type Outcome =
  | { readonly _tag: "Enriched"; readonly source: ContentText.ContentText["source"] | "none" }
  | { readonly _tag: "Skipped" }
  | { readonly _tag: "Missing" }
  | { readonly _tag: "Deferred" }
  | { readonly _tag: "Failed"; readonly reason: string };

export type EnrichError =
  | ContentHttp.ContentFetchError
  | ClassifyLink.ClassifyError
  | Ai.AiError
  | Vectors.VectorsError
  | Blobs.BlobsError
  | D1Database.DatabaseError;

export type Requirements =
  | EnrichmentRepo.EnrichmentRepo
  | HttpClient.HttpClient
  | LanguageModel.LanguageModel
  | Ai.Ai
  | Vectors.Vectors
  | Blobs.Blobs
  | LinksRepo.LinksRepo
  | LinkEvents.LinkEvents
  | AiQuota.AiQuota
  | Security.CurrentUser;

const decodeUrl = Schema.decodeUnknownOption(Link.Url);
const decodeAuthor = Schema.decodeUnknownOption(Link.LinkAuthor);

const encodePost = Schema.encodeSync(Link.LinkPost);

const usableTitle = Option.filter((title: string) => !JunkFilter.isSiteNameTitle(title));

const fetchContent = (url: string) =>
  FetchContent.fetchContent(url).pipe(
    Effect.map(Option.some),
    Effect.catchIf(
      (error) => !error.isTransient,
      (error) =>
        Effect.as(
          Effect.logWarning(`enrichment: no content for ${url} (${error.reason})`),
          Option.none<ContentText.ContentText>(),
        ),
    ),
  );

export const enrichLink = (id: Link.LinkId): Effect.Effect<Outcome, EnrichError, Requirements> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const found = yield* repo.find(id);
    if (Option.isNone(found)) return { _tag: "Missing" } as const;
    const link = found.value;
    if (link.enrichedAt !== null || link.enrichmentError !== null) {
      return { _tag: "Skipped" } as const;
    }

    const quota = yield* AiQuota.AiQuota;
    if (!(yield* quota.reserve)) {
      yield* repo.untake(id);
      return { _tag: "Deferred" } as const;
    }
    return yield* enrichReserved(link).pipe(
      Effect.onExit((exit) =>
        exit._tag === "Success" && exit.value._tag === "Enriched"
          ? Effect.void
          : Effect.ignore(quota.release),
      ),
    );
  }).pipe(Effect.withSpan("enrichLink", { attributes: { linkId: id } }));

const enrichReserved = (
  link: EnrichmentRepo.LinkToEnrich,
): Effect.Effect<Outcome, EnrichError, Requirements> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const { id } = link;

    const policy = yield* EnrichPolicy.EnrichPolicy;
    const content =
      link.enrichmentAttempts >= policy.maxRequeues
        ? FetchContent.withoutFetch(link.url)
        : yield* fetchContent(link.url);
    const text = Option.match(content, { onNone: () => "", onSome: (c) => c.text });
    if (text !== "") yield* StoreText.storeText(id, text);

    const post = Option.flatMapNullishOr(content, (c) => c.post);
    const readPost = Option.filter(post, (p) => p.state === "available");
    const staleTitle = Option.fromNullishOr(link.title).pipe(
      Option.filter((stored) => Option.isSome(readPost) || JunkFilter.isSiteNameTitle(stored)),
    );
    const title = (
      Option.isSome(readPost)
        ? Option.none<string>()
        : usableTitle(Option.fromNullishOr(link.title))
    ).pipe(
      Option.orElse(() => usableTitle(Option.flatMap(content, (c) => c.title))),
      Option.map((t) => ContentText.truncate(t.trim(), maxTitleLength)),
    );
    const classified = yield* ClassifyLink.classifyLink({ url: link.url, title, content }).pipe(
      Effect.map(Option.some),
      Effect.catchIf(
        (error) => error.permanent,
        (error) => {
          const reason = `classify: ${error.cause.reason._tag}`;
          return repo
            .markFailed(id, reason)
            .pipe(
              Effect.andThen(Effect.logWarning(`enrichment: ${id} failed permanently (${reason})`)),
              Effect.as(Option.none<ClassifyLink.Classification>()),
            );
        },
      ),
    );
    if (Option.isNone(classified)) {
      return { _tag: "Failed", reason: "classify" } as const;
    }
    const classification = classified.value;
    const summary = readPost.pipe(
      Option.filter(FetchXPost.isShort),
      Option.map((p) => p.text.trim()),
      Option.orElse(() => classification.summary),
    );

    yield* EmbedLink.embedLink(id, {
      title,
      summary: Option.getOrElse(summary, () => ""),
      tags: classification.tags,
      text,
    });

    const now = yield* DateTime.now;
    const imageSize = content.pipe(Option.flatMap((c) => c.imageSize ?? Option.none()));
    yield* repo.save(id, {
      title: Option.getOrNull(title),
      staleTitle: Option.getOrNull(staleTitle),
      summary: Option.getOrNull(summary),
      type: classification.type,
      language: Option.getOrNull(
        Option.orElse(classification.language, () => Option.flatMap(content, (c) => c.language)),
      ),
      text: text === "" ? null : ContentText.truncate(text, maxSearchTextLength),
      imageUrl: content.pipe(
        Option.flatMap((c) => c.imageUrl),
        Option.flatMap(decodeUrl),
        Option.getOrNull,
      ),
      coverWidth: imageSize.pipe(
        Option.map((size) => size.width),
        Option.getOrNull,
      ),
      coverHeight: imageSize.pipe(
        Option.map((size) => size.height),
        Option.getOrNull,
      ),
      author: content.pipe(
        Option.flatMap((c) => c.author),
        Option.flatMap(decodeAuthor),
        Option.getOrNull,
      ),
      post: Option.getOrNull(Option.map(post, (p) => JSON.stringify(encodePost(p)))),
      canonicalUrl: XPostUrl.target(
        Option.getOrElse(
          Option.map(post, (p) => p.url),
          () => link.url,
        ),
      ).pipe(Option.map(XPostUrl.canonicalUrl), Option.flatMap(decodeUrl), Option.getOrNull),
      tags: classification.tags,
      enrichedAt: DateTime.formatIso(now),
      metadataVersion: EnrichPolicy.metadataVersion,
      vectorVersion: EnrichPolicy.vectorVersion,
    });
    yield* PublishLinkEvent.changed(id);
    return {
      _tag: "Enriched",
      source: Option.match(content, { onNone: () => "none" as const, onSome: (c) => c.source }),
    } as const;
  });
