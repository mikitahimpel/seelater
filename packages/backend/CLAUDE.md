# CLAUDE.md — packages/backend

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: `apps/api` ([CLAUDE.md](../../apps/api/CLAUDE.md)).

## Packages (`@seelater/backend-<dir>`)

| Dir | Contents |
|---|---|
| `links/` | save, list, filter, patch, delete, batch import, rate limit, spaces |
| `enrichment/` | content fetcher (pages, YouTube, X), Claude classifier (`@effect/ai`), embedder, queue consumer, hourly requeue and `metadataVersion` backfill |
| `search/` | FTS5 and Vectorize behind `SearchService` |
| `tabs/` | tab snapshots, saved tabs, devices, silent devices, remote commands |
| `auth/` | passkeys, Google, sessions, API tokens (hashes only), internal mint endpoint, middleware |
| `users/` | `UsersRepo`, invites, members, `ai-quota`, `for-each-user` |
| `digest/` | cron jobs: auto-done of old tabs, weekly digest |
| `server/` | `SeeLaterApi` / `InternalApi` layers, `events-upgrade`, `queue-handler`, `scheduled-handler` |
| `platform/` | Cloudflare bindings as Effect services (D1, Queue, Vectorize, R2, KV, Workers AI, `LinkEvents`), `./testing` in-memory layers |
| `testing/` | synthetic data for dev-only `/_smoke/*` routes |

## Dependencies

- `contracts-*`, `backend-*`, `config-*`, catalog packages. Never `mcp-*`, `web-*`, `ext-*`.
- tsconfig `@seelater/config-tsconfig/workers.json`; `@cloudflare/workers-types` (`catalog:`) in devDependencies.
- Only `platform` touches `env`, `fetch` or bindings; outbound HTTP uses its `HttpClient` layer.

## Rules

- **Everything runs as a user.** Repo methods on user data require `Security.CurrentUser` and
  `user_id = ?` in every statement (reads, writes, joins, FTS). Handlers take the user from
  `Authorization`; the queue consumer from the link (`EnrichmentRepo.ownerOf`, the one unscoped
  read); cron from `ForEachUser.forEachUser`. Vector queries filter on `Vectors.userIdKey` and
  every upsert writes it. Another user's thing is `NotFound`.
- **A layer never captures a user.** Use `ServiceContext.capture`
  (`@seelater/backend-platform/service-context`), not `Effect.context`.
- **AI work is counted.** `AiQuota.reserve` first, release on failure, leave the link pending
  when the quota is used up.
- External services (Google, Anthropic, Workers AI, YouTube) sit behind a service; tests mock them.
- Retries and timeouts use `Schedule`.
- **Every write that changes a link publishes** via `@seelater/backend-links/publish-link-event`
  (`updated`, `deleted`, `changed(id)`, `saved(links)`; never fails). A tabs report publishes
  `tabs.updated`. Change links through `UpdateLink` / `DeleteLink`, not the repo.
- SQL lives with the feature that owns the table. Migrations only in
  `apps/api/migrations/NNNN-<name>.sql`.

## Testing

- `@effect/vitest`; provide the feature layer plus `@seelater/backend-platform/testing`.
- `Testing.layerDatabase` (`./testing-schema`, a copy of the migrations checked by
  `apps/api/smoke/d1-schema.test.ts`) with users `Testing.owner`, `member`, `otherMember`.
  `Testing.layerCurrentUser()` runs as owner; `Testing.as(user)` as another.
- A feature storing user data has a two-user isolation test.
- D1 runs on `node:sqlite`: `test/tsconfig.json` extends `@seelater/config-tsconfig/node.json` with
  `"types": ["node", "@cloudflare/workers-types"]`.

## Where things live

- `links/src/save/x-post-url.ts`: the one list of X hosts; `enrichment/src/parse-x-post.ts`,
  `fetch-x-post.ts`; fixtures `test/x-post-fixtures.ts`.
- `server/src/handlers.ts`: one handler layer per `SeeLaterApi` group; `api-layer.ts` adds middleware,
  CORS, platform requirements.
- `server/src/queue-handler.ts`: a message names only a link.
- `server/src/scheduled-handler.ts`: cron jobs per user; keep in sync with `crons` in
  `alchemy.run.ts`.
- `server/src/events-upgrade.ts`: `GET /events` WebSocket upgrade; `Origin` must be `WEB_ORIGIN`
  (403); streams capped by `maxStreams`.
- `server/test/user-isolation.test.ts`: **a new endpoint needs a case in its `cases` table.**
  `api-layer.test.ts`: wiring.
