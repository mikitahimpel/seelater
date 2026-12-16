# CLAUDE.md — apps/api

Root [CLAUDE.md](../../CLAUDE.md) and [packages/backend/CLAUDE.md](../../packages/backend/CLAUDE.md) first.

Cloudflare Worker that owns all data: builds the live platform layers from `env` and serves
`@seelater/backend-server`. No business logic.

- Dependencies: `contracts-*`, `backend-*`, `config-*`, catalog packages. Never `mcp-*`, `web-*`,
  `ext-*`. tsconfig `@seelater/config-tsconfig/workers.json`.
- Only the entry touches `env` and the `fetch` / `queue` / `scheduled` arguments; keep it small.

## Rules

- Bindings and personal values (`OWNER_EMAIL`, domain) come from env and Alchemy config; secrets
  are `pass://` references in `.env`.
- `apps/mcp` reaches this Worker through a Service Binding; every endpoint it uses is in the
  contracts `HttpApi`.
- Default `fetch` (the `workers.dev` route and the web Worker's `/api/*` proxy) serves `SeeLaterApi`
  only. The named entrypoint `InternalApi` (`api-layer` `internalLayer`) adds the contracts
  `InternalApi`; only `apps/mcp`'s `API` binding targets it. Never add internal routes to the
  default `fetch`.

## Testing

Whole-Worker only ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)): `smoke/` (D1
migrations as files) and `e2e/` (the real Worker under `alchemy dev`). Layer, wiring and isolation
are tested in `@seelater/backend-server`.

## Files

- `src/worker.ts`: live layers, `fetch` / `queue` / `scheduled`, the `InternalApi` entrypoint, the
  `LinkEvents` Durable Object class (binding `LINK_EVENTS` and its migration in `alchemy.run.ts`).
  503 on `/auth/google/*` until `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` are set. Hands the
  `GET /events` upgrade to `handleEvents`.
- `src/smoke-routes.ts`: dev-only `/_smoke/*` routes (only under `alchemy dev`), data from
  `@seelater/backend-testing/smoke-seed`.
- `src/worker-env.ts`: binding types; keep in sync with the `Api` Worker's `env` in
  `alchemy.run.ts` ([docs/alchemy.md](../../docs/alchemy.md)).
- `migrations/NNNN-<name>.sql`: forward-only, never edit an applied file. A table with user data
  has `user_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE` and indexes starting with
  it; no LIKE or GLOB pattern over 50 bytes. After a change paste the schema the test prints into
  `packages/backend/platform/src/testing-schema.ts`. `smoke/d1-schema.test.ts` checks tables,
  constraints and FTS5 on fresh SQLite.
- `e2e/local-dev-smoke.test.ts`: boots `alchemy dev`; health, D1, queue, live stream.
