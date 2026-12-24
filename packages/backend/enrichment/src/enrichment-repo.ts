import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Security from "@seelater/contracts-api/security";
import * as Link from "@seelater/contracts-domain/link";
import type * as Tag from "@seelater/contracts-domain/tag";
import * as User from "@seelater/contracts-domain/user";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as EnrichPolicy from "./enrich-policy.ts";

export const LinkToEnrich = Schema.Struct({
  id: Link.LinkId,
  url: Schema.String,
  title: Schema.NullOr(Schema.String),
  enrichedAt: Schema.NullOr(Schema.String),
  enrichmentError: Schema.NullOr(Schema.String),
  enrichmentAttempts: Schema.Int,
  imageUrl: Schema.NullOr(Schema.String),
  author: Schema.NullOr(Schema.String),
  metadataVersion: Schema.Int,
});
export type LinkToEnrich = typeof LinkToEnrich.Type;

export interface Enrichment {
  readonly title: string | null;
  readonly staleTitle: string | null;
  readonly summary: string | null;
  readonly type: Link.LinkType;
  readonly language: string | null;
  readonly imageUrl: Link.Url | null;
  readonly coverWidth: number | null;
  readonly coverHeight: number | null;
  readonly author: string | null;
  readonly post: string | null;
  readonly canonicalUrl: Link.Url | null;
  readonly text: string | null;
  readonly tags: ReadonlyArray<Tag.TagName>;
  readonly enrichedAt: string;
  readonly metadataVersion: number;
  readonly vectorVersion: number;
}

export interface Metadata {
  readonly imageUrl: Link.Url | null;
  readonly coverWidth: number | null;
  readonly coverHeight: number | null;
  readonly author: string | null;
  readonly metadataVersion: number;
}

export class EnrichmentRepo extends Context.Service<
  EnrichmentRepo,
  {
    readonly find: (
      id: Link.LinkId,
    ) => Effect.Effect<Option.Option<LinkToEnrich>, D1Database.DatabaseError, Security.CurrentUser>;
    readonly save: (
      id: Link.LinkId,
      enrichment: Enrichment,
    ) => Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly takePending: (options: {
      readonly before: string;
      readonly limit: number;
      readonly maxRequeues: number;
    }) => Effect.Effect<ReadonlyArray<Link.LinkId>, D1Database.DatabaseError, Security.CurrentUser>;
    readonly takeBackfill: (options: {
      readonly metadataVersion: number;
      readonly limit: number;
      readonly maxRequeues: number;
    }) => Effect.Effect<ReadonlyArray<Link.LinkId>, D1Database.DatabaseError, Security.CurrentUser>;
    readonly saveMetadata: (
      id: Link.LinkId,
      metadata: Metadata,
    ) => Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly markFailed: (
      id: Link.LinkId,
      reason: string,
    ) => Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly untake: (
      id: Link.LinkId,
    ) => Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly findVectorBackfill: (options: {
      readonly vectorVersion: number;
      readonly limit: number;
    }) => Effect.Effect<ReadonlyArray<Link.LinkId>, D1Database.DatabaseError, Security.CurrentUser>;
    readonly stampVectors: (
      ids: ReadonlyArray<Link.LinkId>,
      vectorVersion: number,
    ) => Effect.Effect<void, D1Database.DatabaseError, Security.CurrentUser>;
    readonly ownerOf: (
      id: Link.LinkId,
    ) => Effect.Effect<Option.Option<Security.CurrentUser["Service"]>, D1Database.DatabaseError>;
  }
>()("@seelater/backend-enrichment/EnrichmentRepo") {}

const PendingRow = Schema.Struct({ id: Link.LinkId });
const OwnerRow = Schema.Struct({ id: User.UserId, role: User.UserRole });

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);
  const currentUser = Effect.service(Security.CurrentUser);
  const countTake = (userId: User.UserId, ids: ReadonlyArray<Link.LinkId>) =>
    ids.length === 0
      ? Effect.succeed(ids)
      : db
          .run(
            D1Database.sql`UPDATE links SET enrichment_attempts = enrichment_attempts + 1
              WHERE user_id = ${userId}
                AND id IN (SELECT value FROM json_each(${JSON.stringify(ids)}))`,
          )
          .pipe(Effect.as(ids));
  return EnrichmentRepo.of({
    find: (id) =>
      Effect.flatMap(currentUser, (user) =>
        D1Database.queryFirst(LinkToEnrich)(
          D1Database.sql`SELECT id, url, title, enriched_at AS enrichedAt,
            enrichment_error AS enrichmentError, enrichment_attempts AS enrichmentAttempts,
            image_url AS imageUrl, author, metadata_version AS metadataVersion
            FROM links WHERE id = ${id} AND user_id = ${user.id}`,
        ).pipe(provide),
      ),
    save: Effect.fnUntraced(function* (id, e) {
      const user = yield* currentUser;
      const tags = JSON.stringify(e.tags);
      yield* db
        .batch([
          D1Database.sql`UPDATE links SET
            title = CASE WHEN title IS NULL OR title = ${e.staleTitle} THEN ${e.title}
              ELSE title END,
            summary = ${e.summary}, type = COALESCE(type, ${e.type}), language = ${e.language},
            text = ${e.text}, image_url = COALESCE(${e.imageUrl}, image_url),
            cover_width = CASE WHEN ${e.imageUrl} IS NULL THEN cover_width ELSE ${e.coverWidth} END,
            cover_height = CASE WHEN ${e.imageUrl} IS NULL THEN cover_height ELSE ${e.coverHeight} END,
            author = COALESCE(${e.author}, author), post = COALESCE(${e.post}, post),
            enriched_at = ${e.enrichedAt},
            enrichment_error = NULL, enrichment_attempts = 0,
            metadata_version = ${e.metadataVersion}, vector_version = ${e.vectorVersion}
            WHERE id = ${id} AND user_id = ${user.id}`,
          D1Database.sql`UPDATE OR IGNORE links SET canonical_url = ${e.canonicalUrl}
            WHERE id = ${id} AND user_id = ${user.id} AND ${e.canonicalUrl} IS NOT NULL`,
          D1Database.sql`INSERT OR IGNORE INTO tags (name)
            SELECT DISTINCT value FROM json_each(${tags})
            WHERE EXISTS (SELECT 1 FROM links WHERE id = ${id} AND user_id = ${user.id})`,
          D1Database.sql`INSERT OR IGNORE INTO link_tags (link_id, tag_id, user_id)
            SELECT ${id}, tags.id, ${user.id}
            FROM json_each(${tags}) AS t JOIN tags ON tags.name = t.value
            WHERE EXISTS (SELECT 1 FROM links WHERE id = ${id} AND user_id = ${user.id})`,
        ])
        .pipe(Effect.asVoid);
    }),
    takePending: Effect.fn("EnrichmentRepo.takePending")(function* (options) {
      const user = yield* currentUser;
      const rows = yield* D1Database.query(PendingRow)(
        D1Database.sql`SELECT id FROM links WHERE user_id = ${user.id}
          AND enriched_at IS NULL AND enrichment_error IS NULL
          AND created_at < ${options.before} AND enrichment_attempts < ${options.maxRequeues}
          ORDER BY random() LIMIT ${options.limit}`,
      ).pipe(provide);
      return yield* countTake(
        user.id,
        rows.map((row) => row.id),
      );
    }),
    takeBackfill: Effect.fn("EnrichmentRepo.takeBackfill")(function* (options) {
      const user = yield* currentUser;
      const rows = yield* D1Database.query(PendingRow)(
        D1Database.sql`SELECT id FROM links WHERE user_id = ${user.id} AND enriched_at IS NOT NULL
          AND (image_url IS NULL OR author IS NULL OR image_url LIKE ${EnrichPolicy.replaceableImagePatterns[0]}
            OR image_url LIKE ${EnrichPolicy.replaceableImagePatterns[1]})
          AND metadata_version < ${options.metadataVersion}
          AND enrichment_attempts < ${options.maxRequeues}
          ORDER BY random() LIMIT ${options.limit}`,
      ).pipe(provide);
      return yield* countTake(
        user.id,
        rows.map((row) => row.id),
      );
    }),
    saveMetadata: (id, m) =>
      Effect.flatMap(currentUser, (user) =>
        db.run(
          D1Database.sql`UPDATE links SET
            cover_width = CASE WHEN image_url IS NULL
              OR (${m.imageUrl} IS NOT NULL AND (image_url LIKE ${EnrichPolicy.replaceableImagePatterns[0]}
                OR image_url LIKE ${EnrichPolicy.replaceableImagePatterns[1]}))
              THEN ${m.coverWidth} ELSE cover_width END,
            cover_height = CASE WHEN image_url IS NULL
              OR (${m.imageUrl} IS NOT NULL AND (image_url LIKE ${EnrichPolicy.replaceableImagePatterns[0]}
                OR image_url LIKE ${EnrichPolicy.replaceableImagePatterns[1]}))
              THEN ${m.coverHeight} ELSE cover_height END,
            image_url = CASE WHEN image_url IS NULL
              OR (${m.imageUrl} IS NOT NULL AND (image_url LIKE ${EnrichPolicy.replaceableImagePatterns[0]}
                OR image_url LIKE ${EnrichPolicy.replaceableImagePatterns[1]}))
              THEN ${m.imageUrl} ELSE image_url END,
            author = COALESCE(author, ${m.author}), metadata_version = ${m.metadataVersion},
            enrichment_attempts = 0
            WHERE id = ${id} AND user_id = ${user.id} AND enriched_at IS NOT NULL`,
        ),
      ).pipe(Effect.asVoid),
    markFailed: (id, reason) =>
      Effect.flatMap(currentUser, (user) =>
        db.run(
          D1Database.sql`UPDATE links SET enrichment_error = ${reason}
            WHERE id = ${id} AND user_id = ${user.id}`,
        ),
      ).pipe(Effect.asVoid),
    untake: (id) =>
      Effect.flatMap(currentUser, (user) =>
        db.run(
          D1Database.sql`UPDATE links SET enrichment_attempts = MAX(enrichment_attempts - 1, 0)
            WHERE id = ${id} AND user_id = ${user.id}`,
        ),
      ).pipe(Effect.asVoid),
    findVectorBackfill: (options) =>
      Effect.flatMap(currentUser, (user) =>
        D1Database.query(PendingRow)(
          D1Database.sql`SELECT id FROM links WHERE user_id = ${user.id}
            AND enriched_at IS NOT NULL AND vector_version < ${options.vectorVersion}
            ORDER BY seq LIMIT ${options.limit}`,
        ).pipe(
          Effect.map((rows) => rows.map((row) => row.id)),
          provide,
        ),
      ),
    stampVectors: (ids, vectorVersion) =>
      ids.length === 0
        ? Effect.asVoid(currentUser)
        : Effect.flatMap(currentUser, (user) =>
            db.run(
              D1Database.sql`UPDATE links SET vector_version = ${vectorVersion}
                WHERE user_id = ${user.id}
                  AND id IN (SELECT value FROM json_each(${JSON.stringify(ids)}))`,
            ),
          ).pipe(Effect.asVoid),
    ownerOf: (id) =>
      D1Database.queryFirst(OwnerRow)(
        D1Database.sql`SELECT u.id, u.role FROM links l JOIN users u ON u.id = l.user_id
          WHERE l.id = ${id}`,
      ).pipe(provide),
  });
});

export const layer: Layer.Layer<EnrichmentRepo, never, D1Database.Database> =
  Layer.effect(EnrichmentRepo)(make);
