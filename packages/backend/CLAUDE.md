# CLAUDE.md — packages/backend

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is `apps/api` ([CLAUDE.md](../../apps/api/CLAUDE.md)).

## Packages

| Package | Name | Contents |
|---|---|---|
| `links/` | `@stash/backend-links` | Save, list, filter, get, patch, delete, batch import, rate limit, spaces (`GET /spaces`) |
| `enrichment/` | `@stash/backend-enrichment` | Content fetcher (pages, YouTube, posts on X), classifier (Claude via `@effect/ai`) with junk filter, embedder, queue consumer, hourly requeue and metadata backfill (`metadataVersion`) |
| `search/` | `@stash/backend-search` | FTS5 keyword and Vectorize semantic search behind one `SearchService` |
| `tabs/` | `@stash/backend-tabs` | Open-tab snapshots, saved tabs, devices and their mode, silent devices (`device-silence`), remote commands |
| `auth/` | `@stash/backend-auth` | Passkeys, Sign in with Google, methods, sessions, API tokens (hashes only), internal mint endpoint, auth middleware |
| `users/` | `@stash/backend-users` | `UsersRepo`, invites, members, `remove-member`, `ai-quota`, `for-each-user` |
| `digest/` | `@stash/backend-digest` | Cron jobs: auto-done of old tabs on control-mode devices, weekly digest |
| `server/` | `@stash/backend-server` | `StashApi` and `InternalApi` layers (`api-layer`), `events-upgrade`, `queue-handler`, `scheduled-handler` |
| `platform/` | `@stash/backend-platform` | Cloudflare bindings as Effect services |
| `testing/` | `@stash/backend-testing` | Synthetic data for the dev-only `/_smoke/*` routes (`smoke-seed`) |

## May depend on

- `@stash/contracts-*`, `@stash/backend-*`, `@stash/config-*` (dev tooling), third-party catalog packages.
- Never `@stash/mcp-*`, `@stash/web-*` or `@stash/ext-*` (oxlint enforces it).
- tsconfig base: `@stash/config-tsconfig/workers.json`; add `@cloudflare/workers-types` (`catalog:`) to devDependencies.

## Platform

`@stash/backend-platform` is the only package that touches `env`, `fetch` or bindings. It exposes
D1, Queue, Vectorize, R2, KV, Workers AI and the `LinkEvents` Durable Object as Effect services,
and in-memory layers as `./testing`. Outbound HTTP goes through its `HttpClient` layer.

## Rules

- **Everything runs as a user.** A repo method on user data requires `Security.CurrentUser` and has
  `user_id = ?` in every statement (reads, writes, joins, FTS). Handlers take the user from
  `Authorization`; the queue consumer from the message's link (`EnrichmentRepo.ownerOf`, the one
  unscoped read); cron jobs from `ForEachUser.forEachUser`. Vector queries filter on
  `Vectors.userIdKey` and every upsert writes it. Another user's thing is `NotFound`.
- **A layer never captures a user.** Keep context for later calls with `ServiceContext.capture`
  (`@stash/backend-platform/service-context`), never `Effect.context`.
- **AI work is counted.** Reserve first (`AiQuota.reserve`), give it back on failure, leave the link
  pending when the quota is used up (`Deferred`).
- Each feature exposes services and handler layers; `@stash/backend-server` composes them and
  `apps/api` provides the live platform layers.
- External services (Google, Anthropic, Workers AI, YouTube) sit behind a service; tests mock them,
  none calls a real API.
- Retries and timeouts use `Schedule`, not hand-written loops.
- **Every write that changes a link tells the live stream** through
  `@stash/backend-links/publish-link-event` (`updated`, `deleted`, `changed(id)`, `saved(links)`).
  It never fails. A tabs report publishes `tabs.updated` (`replace-tabs-snapshot.ts`). Change links
  through `UpdateLink` / `DeleteLink`, not the repo. The stream is `link-events.ts` and
  `link-events-object.ts` in `@stash/backend-platform`.
- SQL lives next to the feature that owns the table. Migrations are only in
  `apps/api/migrations/NNNN-<name>.sql`.

## Testing

- Vitest with `@effect/vitest`; provide the feature's layer plus `@stash/backend-platform/testing`
  layers. Fixtures are synthetic (`https://example.com/...`).
- Database: `Testing.layerDatabase` (`./testing-schema`, a copy of the migrations checked by
  `apps/api/smoke/d1-schema.test.ts`) with users `Testing.owner`, `Testing.member`,
  `Testing.otherMember`. `Testing.layerCurrentUser()` runs as the owner; `Testing.as(user)` as another.
- A feature that stores user data has a two-user isolation test (`links-isolation.test.ts`, ...).
- The platform testing layer runs D1 on `node:sqlite`: typecheck tests with `test/tsconfig.json`
  extending `@stash/config-tsconfig/node.json` with `"types": ["node", "@cloudflare/workers-types"]`.

## Where things live

- `links/src/save/x-post-url.ts`: the one list of X hosts (save and enrichment);
  `enrichment/src/parse-x-post.ts`, `fetch-x-post.ts`; fixtures in `test/x-post-fixtures.ts`.
- `server/src/handlers.ts`: one handler layer per `StashApi` group; `api-layer.ts` adds middleware,
  CORS and platform requirements.
- `server/src/queue-handler.ts`: a message names only a link; the consumer finds its user.
- `server/src/scheduled-handler.ts`: cron expressions and jobs, run per user. Keep in sync with
  `crons` on the `Api` Worker in `alchemy.run.ts`. One user's failure does not stop the others.
- `server/src/events-upgrade.ts`: WebSocket upgrade of `GET /events` to the user's `LinkEvents`
  object. The router is asked first without upgrade headers (401, or 426 when allowed). The
  `Origin` must be `WEB_ORIGIN` (else 403); the object refuses streams past `maxStreams`.
- `server/test/api-layer.test.ts`: wiring. `server/test/user-isolation.test.ts`: every `StashApi`
  endpoint against another user's data. **A new endpoint needs a case in its `cases` table.**
