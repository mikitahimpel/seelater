import * as Blobs from "@seelater/backend-platform/blobs";
import * as D1Database from "@seelater/backend-platform/d1-database";
import * as LinkEvents from "@seelater/backend-platform/link-events";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as Errors from "@seelater/contracts-domain/errors";
import type * as User from "@seelater/contracts-domain/user";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as UsersRepo from "../users-repo.ts";
import * as RequireOwner from "./require-owner.ts";

export const chunkSize = 500;

const IdRow = Schema.Struct({ id: Schema.String });

const chunks = <A>(items: ReadonlyArray<A>, size: number): Array<ReadonlyArray<A>> => {
  const out: Array<ReadonlyArray<A>> = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
};

export const purgeUser = Effect.fn("purgeUser")(function* (id: User.UserId) {
  const db = yield* D1Database.Database;
  const vectors = yield* Vectors.Vectors;
  const blobs = yield* Blobs.Blobs;
  const events = yield* LinkEvents.LinkEvents;

  yield* db.batch([
    D1Database.sql`DELETE FROM sessions WHERE user_id = ${id}`,
    D1Database.sql`DELETE FROM api_tokens WHERE user_id = ${id}`,
    D1Database.sql`DELETE FROM user_identities WHERE user_id = ${id}`,
    D1Database.sql`DELETE FROM passkeys WHERE user_id = ${id}`,
  ]);
  yield* events.close(id);

  while (true) {
    const rows = yield* D1Database.query(IdRow)(
      D1Database.sql`SELECT id FROM links WHERE user_id = ${id} ORDER BY seq LIMIT ${chunkSize}`,
    );
    if (rows.length === 0) break;
    const ids = rows.map((row) => row.id);
    for (const part of chunks(ids, Vectors.maxDeleteIds)) yield* vectors.deleteByIds(part);
    yield* blobs.deleteMany(ids.map(Blobs.linkTextKey));
    yield* db.run(
      D1Database.sql`DELETE FROM links WHERE user_id = ${id}
        AND id IN (SELECT value FROM json_each(${JSON.stringify(ids)}))`,
    );
  }

  yield* db.batch([
    D1Database.sql`DELETE FROM users WHERE id = ${id} AND role <> 'owner'`,
    D1Database.statement("DELETE FROM tags WHERE id NOT IN (SELECT tag_id FROM link_tags)"),
  ]);
  yield* events.close(id);
});

export const removeMember = Effect.fn("removeMember")(function* (id: User.UserId) {
  yield* RequireOwner.requireOwner;
  const users = yield* UsersRepo.UsersRepo;
  const target = yield* users.findById(id);
  if (Option.isNone(target)) return yield* new Errors.NotFound({ resource: "member", id });
  if (target.value.role === "owner") {
    return yield* new Errors.Conflict({ message: "The owner cannot be removed" });
  }
  yield* purgeUser(id);
  yield* Effect.log(`members: removed ${id}`);
});
