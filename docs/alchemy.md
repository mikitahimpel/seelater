# Alchemy (infrastructure as code)

Cloudflare infrastructure is declared with [Alchemy](https://alchemy.run) v2 in the root
[`alchemy.run.ts`](../alchemy.run.ts). Real deploys: [deploy.md](deploy.md).

## Version

| Package | Version | Where |
|---|---|---|
| `alchemy` | `2.0.0-beta.84` | `pnpm-workspace.yaml` catalog, root `devDependencies` |
| `@alchemy.run/cloudflare` | `2.0.0-beta.84` | same |
| `workerd` (transitive) | `1.20261012.1` | lockfile |

- v2 is **beta** with breaking changes between betas: the pin is exact. Bump `alchemy` and every
  `@alchemy.run/*` package together (exact peer dependency).
- v2 is a different library from v1 (built on Effect v4). Verify APIs against `node_modules/alchemy`,
  `node_modules/@alchemy.run/cloudflare` and <https://alchemy.run/llms.txt>, not memory.
- `workerd` has a postinstall script, allowed under `allowBuilds` in `pnpm-workspace.yaml`. The one
  unmet peer (`capnp-es` wants TypeScript 5 or 6) affects only types.

## What `alchemy.run.ts` declares

| Logical id | Resource | Binding on `Api` |
|---|---|---|
| `Database` | `Cloudflare.D1.Database`, `migrations: ./apps/api/migrations` | `DB` |
| `EnrichmentQueue` | `Cloudflare.Queues.Queue` | `ENRICHMENT_QUEUE` (producer) |
| `Kv` | `Cloudflare.KV.Namespace` (save rate limits) | `KV` |
| `Blobs` | `Cloudflare.R2.Bucket` (page text, transcripts) | `BLOBS` |
| n/a | `Cloudflare.DurableObject("LinkEvents")`: class `LinkEvents` exported by `Api` (SQLite storage; Alchemy writes the migration), holds each user's live streams | `LINK_EVENTS` |
| `Vectors` | `Cloudflare.Vectorize.Index`, 1024-d, cosine. **Deploy only** | `VECTORS` |
| n/a | `Cloudflare.Workers.AI()`. **Deploy only** | `AI` |
| `VectorsUserIndex` | `Cloudflare.Vectorize.MetadataIndex` on `Vectors`, property `userId`. **Deploy only** | none (semantic search filters on it) |
| `Api` | `Cloudflare.Worker`, `main: ./apps/api/src/worker.ts`, `stash-api` | vars `WEB_ORIGIN`, `MCP_ORIGIN`, `OWNER_EMAIL`, `GOOGLE_CLIENT_ID` (when set), `SMOKE_ROUTES`, on deploy `VECTORS_USER_PROPERTY` (from `VectorsUserIndex`, so the Worker deploys after it); secrets `GOOGLE_CLIENT_SECRET` (when set), `ANTHROPIC_API_KEY` (deploy only, when set) |
| `EnrichmentConsumer` | `Cloudflare.Queues.Consumer` | delivers to `Api`'s `queue()` |
| `OAuthState` | `Cloudflare.KV.Namespace` | `OAUTH_KV` on `Mcp` |
| `Mcp` | `Cloudflare.Worker`, `main: ./apps/mcp/src/worker.ts`, `stash-mcp` | `API` (Service Binding to `Api`'s `InternalApi`), `OAUTH_KV`, vars `MCP_ORIGIN`, `WEB_ORIGIN`, `MCP_LEGACY_ORIGINS` (with a domain) |
| `Web` | `Cloudflare.Website.StaticSite`, `cwd: ./apps/web`, `outdir: dist`, `main: ./apps/web/src/web-worker.ts`, `stash-web` | `API` (Service Binding to `Api`), `ASSETS`; with a domain also `MCP` and the custom domain. Runs first for every path but `/assets/*` and `/downloads/*` (`runWorkerFirst`). See [deploy.md](deploy.md#same-origin-api), [deploy.md](deploy.md#custom-domain) |

- `Api` is an **async Worker**: `main` is a plain module exporting `fetch`, `queue`, `scheduled`;
  bindings come from the `env` prop. Worker code never imports Alchemy. Binding types live in
  `apps/api/src/worker-env.ts` and must match `env` in `alchemy.run.ts` (kept by hand:
  `Cloudflare.InferEnv` would make `apps/api` import the root stack file across a package boundary).
- **Physical names** derive from stack (`stash`), stage and logical id
  (`stash-enrichmentqueue-<stage>-<hash>`). `prod` pins them (`PROD_NAMES`,
  [deploy.md](deploy.md#state)). The account comes from `CLOUDFLARE_ACCOUNT_ID` or an Alchemy
  profile, read only by `deploy`. The one committed personal value is `prod`'s hostname
  (`PROD_DOMAIN`); `OWNER_EMAIL` comes from env only.
- **State.** `prod` keeps state in the D1 database `stash-alchemy-state`
  ([deploy.md](deploy.md#state)). `alchemy dev` and other stages use `State.localState()` in
  `.alchemy/` (gitignored). A deployed stage's state holds the account id and Worker secrets in
  plaintext: keep it private.
- Deployed Workers have fixed names (`stash-api`, `stash-mcp`, `stash-web` on `prod`, `-<stage>`
  elsewhere), so the stack derives their `workers.dev` origins from the account subdomain before
  they exist (api and SPA need each other's origin; Alchemy outputs alone would cycle).
- A stage with a domain (`STASH_DOMAIN`; `prod` has a committed default) is served on it: `Web` gets
  the `domain` prop and serves MCP under `/mcp`; both origins are `https://<domain>`. `alchemy dev`
  never has a domain.

Config read by the stack (optional under `alchemy dev`):

| Env var | Default | Meaning |
|---|---|---|
| `STASH_API_PORT` | `8787` | local port of `Api` (`strictPort`) |
| `STASH_API_HOST` | `0.0.0.0` | local bind host |
| `STASH_DOMAIN` | none under `alchemy dev`; committed `PROD_DOMAIN` on `prod`; none elsewhere | hostname of a deployed stage (a zone of the account); both origins become `https://<domain>`. Empty keeps `workers.dev` |
| `STASH_WEB_ORIGIN` | `http://localhost:5173` under dev; `https://stash-web.<subdomain>.workers.dev` on a deploy without a domain | `WEB_ORIGIN` on `Api`: the only CORS origin (only a SPA with a cross-origin `VITE_API_BASE_URL` needs it) and the only `Origin` of a cookie-authenticated live stream. Also baked into the served extension |
| `OWNER_EMAIL` | none (never committed) | `Api`: first Google sign-in with this address becomes the owner's ([deploy.md](deploy.md#the-owners-first-sign-in)) |
| `STASH_MCP_PORT` | `8790` | local port of `Mcp` (`strictPort`) |
| `STASH_MCP_ORIGIN` | `http://localhost:$STASH_MCP_PORT` under dev; `https://stash-mcp.<subdomain>.workers.dev` on a deploy without a domain | `MCP_ORIGIN` on `Mcp`: OAuth issuer and resource origin (resource `<origin>/mcp`) |
| `STASH_WEB_PORT` | `8791` | local port of `Web` (not strict) |
| `STASH_WEB_HOST` | `0.0.0.0` | local bind host of `Web` |
| `ANTHROPIC_API_KEY` (secret) | never read by `alchemy dev`, optional on deploy | the classifier's key on `Api` |
| `CLOUDFLARE_WORKERS_SUBDOMAIN` | read from the Cloudflare API on deploy | the account's `workers.dev` subdomain |
| `ALCHEMY_STAGE` | `dev_$USER` (dev), `live_$USER` (deploy) | stage: physical names and state folder |

## Local development (no credentials)

```sh
pnpm dev:api            # = alchemy dev
curl -sf http://localhost:8787/health   # {"status":"ok"}
curl -sf http://localhost:8790/.well-known/oauth-authorization-server   # Mcp: OAuth metadata
curl -sf http://localhost:8791/links    # the SPA's index.html (SPA fallback)
```

- `Web` runs `pnpm run build` in `apps/web` (memoized on the app, `packages/web/*` sources and the
  lockfile: `apps/web/scripts/build-memo.ts`) and serves `apps/web/dist` from a local Worker.
  `/api/*` goes to the local `Api` through the Service Binding; unknown paths fall back to
  `index.html`.
- For hot reload run `pnpm dev:web` (Vite on `http://0.0.0.0:5173`) next to `pnpm dev:api`. It
  proxies `/api` to `alchemy dev` (`http://localhost:8787`, or `STASH_DEV_API_URL`), prefix stripped.

`alchemy dev` runs the stack under `node --watch`. Every resource has a local provider (the plan
shows `create (local)`), so it makes **no Cloudflare API calls**:

- `Api` runs in **workerd** at `http://0.0.0.0:8787` and hot reloads on `apps/api/src/**` changes.
- D1 is a local SQLite simulator under `.alchemy/local/d1/`; KV a local simulator; the queue a local
  broker with batching, retry and dead-letter, wired to `Api`'s `queue()`.
- Logs go to the terminal and `.alchemy/log/<stage>/Api/*.log`.
- Stop with Ctrl-C (SIGINT), which also stops workerd and the sidecar. SIGTERM to only the `pnpm`
  wrapper (e.g. `timeout`) leaves them running: signal the process group.

### Smoke test

`apps/api/e2e/local-dev-smoke.test.ts` (run by `pnpm --filter @stash/api test`) spawns
`alchemy dev --stage smoke` from the repo root with every `CLOUDFLARE_*` variable removed and
`STASH_API_PORT=8788` (or `STASH_SMOKE_PORT`), then checks:

1. `GET /health` is 200 `{"status":"ok"}`.
2. `StashApi`: `GET /links` without credentials is 401. `POST /_smoke/api-token` seeds a device and
   a synthetic token hash; that bearer token lists itself on `GET /tokens`, saves a link twice on
   `POST /links` (same link), finds it on `GET /links`, and gets 501 `NotImplemented` from
   `GET /devices`. A CORS preflight from `STASH_WEB_ORIGIN` is allowed with credentials; other
   origins are not.
3. `POST /_smoke/d1` inserts and reads back a row; `GET /_smoke/schema` lists the tables, showing
   the migrations were applied.
4. `POST /_smoke/queue` sends one `EnrichmentMessage`; the test waits for the consumer's
   `enrichment: received <linkId>` log line.

`POST /_smoke/seed` (synthetic devices, links, open tabs:
`packages/backend/testing/src/smoke-seed.ts`) and `POST /_smoke/session` (a web session from a token
hash) serve the web screenshots ([design.md](design.md#screenshots)).

The `/_smoke/*` routes (`apps/api/src/smoke-routes.ts`) answer only when the `SMOKE_ROUTES` binding
is `"on"`, which `alchemy.run.ts` sets only when `ALCHEMY_DEV` is true.

The Worker builds the `HttpRouter.toWebHandler` app once at module scope from the `env` export of
`cloudflare:workers`, on Effect's sync scheduler (global scope allows no timers). The same wiring
runs on Node in `packages/backend/server/test/api-layer.test.ts` with in-memory platform layers.

## What needs real credentials

- `alchemy deploy`, `plan`, `destroy`, `logs`, `drift` against a live stage ([deploy.md](deploy.md)).
- Any resource **without** a local provider, even under `alchemy dev`: it deploys to the real cloud
  in the dev stage. As of beta.84 that is **Vectorize** (its local client calls the Cloudflare HTTP
  API) and Workers AI inference, and anything wrapped in `.pipe(Alchemy.remote())`. Keep such
  resources behind backend services so tests use fakes and `pnpm dev:api` stays credential-free.

```sh
PROTON_PASS_AGENT_REASON="stash deploy" pp run --env-file .env -- pnpm exec alchemy deploy --stage prod --yes
```

Alchemy prefers the shell environment over the `.env` it auto-loads. Do **not** pass
`--env-file .env` to `alchemy`: the file would win and Alchemy would read the literal `pass://`
references.

## Gotchas

- Alchemy auto-loads `.env` from the working directory; it holds only `pass://` references.
- `alchemy dev` defaults to stage `dev_$USER`, with state per checkout (`.alchemy/` in the worktree).
  Worktrees collide only on local ports (`STASH_API_PORT`) and, once any exist, cloud resources: use
  `--stage dev_<worktree>`.
- Switching a resource between local and live (dev to deploy, or adding `remote()`) plans a
  **replacement**; local data never becomes cloud data.
- Alchemy reads its config through `effect/Config` (`Config.Port`, `Config.String`,
  `Alchemy.ALCHEMY_DEV`) at construction time, not `process.env`.
- `alchemy` and `@alchemy.run/cloudflare` declare `@effect/platform-node` and `@effect/platform-bun`
  as optional peers; the CLI runs on Node, so the root installs `@effect/platform-node` (catalog
  `4.0.6`).
- `alchemy.run.ts` is typechecked by the root `typecheck:root` task (root `tsconfig.json`, Node
  base). `apps/api`'s `test` task lists `alchemy.run.ts` as a turbo input.

## Adding more resources

APIs as documented for beta.84; **none exercised yet**. Check them when adding.

| Need | Declare | Bind on the async `Api` Worker | Local in dev? |
|---|---|---|---|
| R2 bucket | `Cloudflare.R2.Bucket("PageText")` | `env: { PAGE_TEXT: bucket }` → `R2Bucket` | yes |
| Vectorize index | `Cloudflare.Vectorize.Index("Embeddings", { dimensions: 1024, metric: "cosine" })` | documented only for Effect-native Workers (`Cloudflare.Vectorize.SearchIndex(index)`); async `env` support unconfirmed | **no** |
| Workers AI | n/a | `env: { AI: Cloudflare.Workers.AI() }` → `Ai` | **no** |
| Cron triggers | `crons: ["0 3 * * *"]` on `Cloudflare.Worker` | export `scheduled()` from `worker.ts` | yes; trigger via `/cdn-cgi/handler/scheduled` |
| Static Assets | `Cloudflare.Website.Vite("Web", { … })`, or a Worker with `assets: "./dist"` | `env.ASSETS` | yes |
| Secrets | `effect/Config` / `Redacted` on `env`, or Secrets Store | `env: { ANTHROPIC_API_KEY: Config.Redacted("ANTHROPIC_API_KEY") }` → `string` | yes |

Docs: [local dev](https://alchemy.run/cloudflare/local-development),
[Workers](https://alchemy.run/cloudflare/compute/workers),
[D1](https://alchemy.run/cloudflare/data/d1), [Queues](https://alchemy.run/cloudflare/messaging/queues),
[R2](https://alchemy.run/cloudflare/data/r2), [KV](https://alchemy.run/cloudflare/data/kv),
[Vectorize](https://alchemy.run/cloudflare/ai/vectorize),
[Workers AI](https://alchemy.run/cloudflare/ai/workers-ai),
[Cron](https://alchemy.run/cloudflare/messaging/cron),
[Static sites](https://alchemy.run/cloudflare/frontend/static-site),
[Secrets & env](https://alchemy.run/cloudflare/security/secrets-env),
[State store](https://alchemy.run/state-store).
