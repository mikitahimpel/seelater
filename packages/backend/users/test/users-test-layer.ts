import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Testing from "@seelater/backend-platform/testing";
import type * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as AiQuota from "../src/ai-quota.ts";
import * as InvitesRepo from "../src/invites/invites-repo.ts";
import * as UsersRepo from "../src/users-repo.ts";

export const layer = Layer.mergeAll(UsersRepo.layer, InvitesRepo.layer, AiQuota.layer).pipe(
  Layer.provideMerge(
    Layer.mergeAll(
      Testing.layerDatabase,
      Testing.layerVectors,
      Testing.layerBlobs,
      Testing.layerLinkEvents,
      Testing.layerCurrentUser(),
    ),
  ),
);

export const insertLink = (
  user: Security.CurrentUser["Service"],
  id: string,
  options: { readonly enriched?: boolean; readonly tag?: string } = {},
) =>
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    const url = `https://example.com/${id}`;
    yield* db.run(
      D1Database.sql`INSERT INTO links (id, user_id, url, canonical_url, title, enriched_at)
        VALUES (${id}, ${user.id}, ${url}, ${url}, ${`Title of ${id}`},
          ${options.enriched === false ? null : "2026-01-01T00:00:00.000Z"})`,
    );
    if (options.tag !== undefined) {
      yield* db.batch([
        D1Database.sql`INSERT OR IGNORE INTO tags (name) VALUES (${options.tag})`,
        D1Database.sql`INSERT INTO link_tags (link_id, tag_id, user_id)
          SELECT ${id}, id, ${user.id} FROM tags WHERE name = ${options.tag}`,
      ]);
    }
  });

export const count = (table: string, user: Security.CurrentUser["Service"]) =>
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    const rows = yield* db.all(
      D1Database.statement(`SELECT COUNT(*) AS n FROM ${table} WHERE user_id = ?`, user.id),
    );
    return Number(rows[0]?.["n"]);
  });
