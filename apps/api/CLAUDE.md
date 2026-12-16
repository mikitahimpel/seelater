# CLAUDE.md — apps/api

Read the root [CLAUDE.md](../../CLAUDE.md) and [packages/backend/CLAUDE.md](../../packages/backend/CLAUDE.md) first.

The Cloudflare Worker that owns all data: the composition root of the backend context. It builds
the live platform layers from `env` and serves `@stash/backend-server`. No business logic here.

## May depend on

- `@stash/contracts-*`, `@stash/backend-*`, `@stash/config-*`, catalog packages. Never `@stash/mcp-*`,
  `@stash/web-*` or `@stash/ext-*`. tsconfig base: `@stash/config-tsconfig/workers.json`.
- Only the entry may touch `env` and the `fetch` / `queue` / `scheduled` arguments.

## Rules

- Keep the entry small: build layers, compose handlers, export `fetch`, `queue`, `scheduled`.
- Bindings and personal values (`OWNER_EMAIL`, domain) come from env and Alchemy config. Secrets are
  `pass://` references in `.env`.
- `apps/mcp` reaches this Worker through a Service Binding: every endpoint it uses is in the
  contracts `HttpApi`.
- Default `fetch` (the `workers.dev` route and the web Worker's `/api/*` proxy) serves `StashApi`
  only. The named entrypoint `InternalApi` (`@stash/backend-server/api-layer` `internalLayer`)
  adds the contracts `InternalApi`; only `apps/mcp`'s `API` binding targets it. Never add internal
  routes to the default `fetch`.

## Testing

Only whole-Worker checks ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)):
`smoke/` (the D1 migrations as files) and `e2e/` (the real Worker under `alchemy dev`). The layer,
wiring and isolation are tested in `@stash/backend-server`.

## Files

- `src/worker.ts`: live layers, `fetch` / `queue` / `scheduled` over `@stash/backend-server`, the
  `InternalApi` entrypoint, the `LinkEvents` Durable Object class (shell over `LinkEventsObject`;
  binding `LINK_EVENTS` and its migration are in `alchemy.run.ts`). Answers 503 on `/auth/google/*`
  until `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` are set (passkeys always work). Hands the
  `GET /events` upgrade to `handleEvents`.
- `src/smoke-routes.ts`: dev-only `/_smoke/*` routes (only under `alchemy dev`) with data from
  `@stash/backend-testing/smoke-seed`, including `/_smoke/invite` and `/_smoke/sign-in-methods`.
- `src/worker-env.ts`: binding types; keep in sync with the `Api` Worker's `env` in
  `alchemy.run.ts` ([docs/alchemy.md](../../docs/alchemy.md)).
- `migrations/NNNN-<name>.sql`: forward-only, never edit an applied file; applied in order by
  Alchemy. A table with user data has `user_id TEXT NOT NULL REFERENCES users (id) ON DELETE
  CASCADE` and indexes that start with it; no LIKE or GLOB pattern over 50 bytes. After a change,
  paste the schema the test prints into `packages/backend/platform/src/testing-schema.ts`.
  `smoke/d1-schema.test.ts` checks tables, constraints and FTS5 on a fresh SQLite.
- `e2e/local-dev-smoke.test.ts`: boots `alchemy dev`; checks health, D1, queue and the live stream.
