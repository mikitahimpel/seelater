import type * as LinksRepo from "@seelater/backend-links/links-repo";
import * as PublishLinkEvent from "@seelater/backend-links/publish-link-event";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as LinkEvents from "@seelater/backend-platform/link-events";
import type * as Security from "@seelater/contracts-api/security";
import * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import type * as ContentHttp from "./content-http.ts";
import type * as ContentText from "./content-text.ts";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as EnrichmentRepo from "./enrichment-repo.ts";
import * as FetchContent from "./fetch-content.ts";

export type Outcome =
  | { readonly _tag: "Backfilled"; readonly filled: ReadonlyArray<"imageUrl" | "author"> }
  | { readonly _tag: "Skipped" }
  | { readonly _tag: "Missing" };

export type BackfillError = ContentHttp.ContentFetchError | D1Database.DatabaseError;

export type Requirements =
  | EnrichmentRepo.EnrichmentRepo
  | HttpClient.HttpClient
  | LinksRepo.LinksRepo
  | LinkEvents.LinkEvents
  | Security.CurrentUser;

const decodeUrl = Schema.decodeUnknownOption(Link.Url);
const decodeAuthor = Schema.decodeUnknownOption(Link.LinkAuthor);

const fetchMetadata = (url: string) =>
  FetchContent.fetchMetadata(url).pipe(
    Effect.map(Option.some),
    Effect.catchIf(
      (error) => !error.isTransient,
      (error) =>
        Effect.as(
          Effect.logWarning(`backfill: no metadata for ${url} (${error.reason})`),
          Option.none<ContentText.ContentText>(),
        ),
    ),
  );

export const isDue = (link: EnrichmentRepo.LinkToEnrich): boolean =>
  link.enrichedAt !== null &&
  (link.imageUrl === null ||
    link.author === null ||
    EnrichPolicy.isReplaceableImage(link.imageUrl)) &&
  link.metadataVersion < EnrichPolicy.metadataVersion;

export const backfillMetadata = (
  id: Link.LinkId,
): Effect.Effect<Outcome, BackfillError, Requirements> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const found = yield* repo.find(id);
    if (Option.isNone(found)) return { _tag: "Missing" } as const;
    const link = found.value;
    if (!isDue(link)) return { _tag: "Skipped" } as const;

    const policy = yield* EnrichPolicy.EnrichPolicy;
    const content =
      link.enrichmentAttempts >= policy.maxRequeues
        ? FetchContent.withoutFetch(link.url)
        : yield* fetchMetadata(link.url);
    const imageUrl = content.pipe(
      Option.flatMap((c) => c.imageUrl),
      Option.flatMap(decodeUrl),
      Option.getOrNull,
    );
    const author = content.pipe(
      Option.flatMap((c) => c.author),
      Option.flatMap(decodeAuthor),
      Option.getOrNull,
    );
    const imageSize = content.pipe(Option.flatMap((c) => c.imageSize ?? Option.none()));
    yield* repo.saveMetadata(id, {
      imageUrl,
      coverWidth: imageSize.pipe(
        Option.map((size) => size.width),
        Option.getOrNull,
      ),
      coverHeight: imageSize.pipe(
        Option.map((size) => size.height),
        Option.getOrNull,
      ),
      author,
      metadataVersion: EnrichPolicy.metadataVersion,
    });
    const filled: Array<"imageUrl" | "author"> = [];
    const imageChanged =
      imageUrl !== null &&
      (link.imageUrl === null || link.imageUrl !== imageUrl) &&
      (link.imageUrl === null || EnrichPolicy.isReplaceableImage(link.imageUrl));
    if (imageChanged) filled.push("imageUrl");
    if (link.author === null && author !== null) filled.push("author");
    if (filled.length > 0) yield* PublishLinkEvent.changed(id);
    return { _tag: "Backfilled", filled } as const;
  }).pipe(Effect.withSpan("backfillMetadata", { attributes: { linkId: id } }));
