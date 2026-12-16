# Alchemy (infrastructure as code)

Cloudflare infrastructure is declared with [Alchemy](https://alchemy.run) v2 in the root
[`alchemy.run.ts`](../alchemy.run.ts). Real deploys: [deploy.md](deploy.md).

## Version

`alchemy` and `@alchemy.run/cloudflare` are both `2.0.0-beta.84` (pnpm catalog, root
`devDependencies`).

- v2 is beta with breaking changes between betas: the pin is exact; bump `alchemy` and every
  `@alchemy.run/*` package together. It is not v1 (Effect v4): verify APIs against
  `node_modules/alchemy`, `node_modules/@alchemy.run/cloudflare` and <https://alchemy.run/llms.txt>.

## What `alchemy.run.ts` declares

| Logical id | Resource | Binding on `Api` |
|---|---|---|
| `Database` | `Cloudflare.D1.Database`, `migrations: ./apps/api/migrations` | `DB` |
| `EnrichmentQueue` | `Cloudflare.Queues.Queue` | `ENRICHMENT_QUEUE` (producer) |
| `Kv` | `Cloudflare.KV.Namespace` (save rate limits) | `KV` |
| `Blobs` | `Cloudflare.R2.Bucket` (page text, transcripts) | `BLOBS` |
| n/a | `Cloudflare.DurableObject("LinkEvents")` (SQLite, each user's live streams) | `LINK_EVENTS` |
| `Vectors` | `Cloudflare.Vectorize.Index`, 1024-d, cosine. Deploy only | `VECTORS` |
| n/a | `Cloudflare.Workers.AI()`. Deploy only | `AI` |
| `VectorsUserIndex` | `Cloudflare.Vectorize.MetadataIndex` on `Vectors`, property `userId`. Deploy only | none |
| `Api` | `Cloudflare.Worker`, `./apps/api/src/worker.ts`, `stash-api` | vars `WEB_ORIGIN`, `MCP_ORIGIN`, `OWNER_EMAIL`, `GOOGLE_CLIENT_ID`, `SMOKE_ROUTES`, `VECTORS_USER_PROPERTY` (deploy); secrets `GOOGLE_CLIENT_SECRET`, `ANTHROPIC_API_KEY` (deploy) |
| `EnrichmentConsumer` | `Cloudflare.Queues.Consumer` | `Api`'s `queue()` |
| `OAuthState` | `Cloudflare.KV.Namespace` | `OAUTH_KV` on `Mcp` |
| `Mcp` | `Cloudflare.Worker`, `./apps/mcp/src/worker.ts`, `stash-mcp` | `API` (Service Binding to `Api`'s `InternalApi`), `OAUTH_KV`, vars `MCP_ORIGIN`, `WEB_ORIGIN`, `MCP_LEGACY_ORIGINS` |
| `Web` | `Cloudflare.Website.StaticSite`, `cwd: ./apps/web`, `./apps/web/src/web-worker.ts`, `stash-web` | `API`, `ASSETS`; with a domain also `MCP` and the custom domain. See [deploy.md](deploy.md#same-origin-api), [deploy.md](deploy.md#custom-domain) |

- `Api` is an async Worker: `main` exports `fetch`, `queue`, `scheduled`; bindings come from the
  `env` prop; Worker code never imports Alchemy. Binding types in `apps/api/src/worker-env.ts` must
  match `env` in `alchemy.run.ts` (by hand).
- Physical names derive from stack, stage and logical id; `prod` pins them (`PROD_NAMES`,
  [deploy.md](deploy.md#state)). The account comes from `CLOUDFLARE_ACCOUNT_ID` or an Alchemy
  profile, read only by `deploy`. `OWNER_EMAIL` comes from env only.
- State: `prod` in D1 `stash-alchemy-state` ([deploy.md](deploy.md#state)); other stages in
  `.alchemy/` (gitignored). It holds the account id and Worker secrets in plaintext.
- A stage with a domain (`SEELATER_DOMAIN`) gives `Web` the `domain` prop and serves MCP under `/mcp`;
  both origins are `https://<domain>`. `alchemy dev` never has one.

Config env vars (optional under `alchemy dev`): `SEELATER_API_PORT` 8787, `SEELATER_MCP_PORT` 8790,
`SEELATER_WEB_PORT` 8791 (and `*_HOST` `0.0.0.0`); `SEELATER_DOMAIN` (none; `PROD_DOMAIN` on `prod`; empty
keeps `workers.dev`); `STASH_WEB_ORIGIN` (`http://localhost:5173` in dev, else the `workers.dev`
address): `WEB_ORIGIN` on `Api`, the only CORS origin and the only `Origin` of a cookie-authenticated
live stream, baked into the served extension; `SEELATER_MCP_ORIGIN` (`http://localhost:$SEELATER_MCP_PORT`
in dev): `MCP_ORIGIN` on `Mcp`, the OAuth issuer and resource origin; `OWNER_EMAIL`
([deploy.md](deploy.md#the-owners-first-sign-in)); `ANTHROPIC_API_KEY` (not read by `alchemy dev`);
`CLOUDFLARE_WORKERS_SUBDOMAIN` (from the API); `ALCHEMY_STAGE` (`dev_$USER`, `live_$USER` on deploy).

## Local development (no credentials)

```sh
pnpm dev:api            # = alchemy dev
curl -sf http://localhost:8787/health   # {"status":"ok"}
curl -sf http://localhost:8790/.well-known/oauth-authorization-server   # Mcp: OAuth metadata
curl -sf http://localhost:8791/links    # the SPA's index.html (SPA fallback)
```

- `Web` builds `apps/web` (memoized: `apps/web/scripts/build-memo.ts`) and serves `dist`; `/api/*`
  goes to the local `Api`. Hot reload: `pnpm dev:web` (port 5173) proxies `/api` to
  `http://localhost:8787` (or `SEELATER_DEV_API_URL`).
- `alchemy dev` makes no Cloudflare API calls: `Api` runs in workerd on `0.0.0.0:8787` and hot
  reloads; D1 and KV are local simulators (`.alchemy/local/`); the queue is a local broker with
  batching, retry and dead-letter. Logs: terminal and `.alchemy/log/<stage>/Api/*.log`.
- Stop with Ctrl-C; signal the process group, not only the `pnpm` wrapper.

### Smoke test

`apps/api/e2e/local-dev-smoke.test.ts` (run by `pnpm --filter @seelater/api test`) spawns
`alchemy dev --stage smoke` with every `CLOUDFLARE_*` variable removed and `SEELATER_API_PORT=8788`
(or `SEELATER_SMOKE_PORT`), then checks:

1. `GET /health` is 200.
2. `GET /links` without credentials is 401. `POST /_smoke/api-token` seeds a device and token; that
   token lists itself on `GET /tokens`, saves a link twice on `POST /links` (same link), finds it on
   `GET /links`, gets 501 `NotImplemented` from `GET /devices`. A CORS preflight from
   `STASH_WEB_ORIGIN` is allowed with credentials; other origins are not.
3. `POST /_smoke/d1` and `GET /_smoke/schema` show the migrations applied.
4. `POST /_smoke/queue` sends one message; the consumer logs `enrichment: received <linkId>`.

`/_smoke/*` (`apps/api/src/smoke-routes.ts`) answers only when `SMOKE_ROUTES` is `"on"` (set only
when `ALCHEMY_DEV` is true); `/_smoke/seed` and `/_smoke/session` serve the web screenshots
([design.md](design.md#screenshots)).

## What needs real credentials

- `alchemy deploy`, `plan`, `destroy`, `logs`, `drift` against a live stage ([deploy.md](deploy.md)).
- Any resource without a local provider, even under `alchemy dev`: it deploys to the real cloud. As
  of beta.84: Vectorize, Workers AI inference, anything in `.pipe(Alchemy.remote())`. Keep these
  behind backend services so tests use fakes and `pnpm dev:api` stays credential-free.

```sh
PROTON_PASS_AGENT_REASON="seelater deploy" pp run --env-file .env -- pnpm exec alchemy deploy --stage prod --yes
```

Never pass `--env-file .env` to `alchemy`: it would read the literal `pass://` references.

## Gotchas

- `alchemy dev` defaults to stage `dev_$USER`, state per checkout. Worktrees collide on local ports
  and cloud resources: use `--stage dev_<worktree>`.
- Switching a resource between local and live (or adding `remote()`) plans a replacement.
- Config is read through `effect/Config` at construction time, not `process.env`.
- `alchemy.run.ts` is typechecked by the root `typecheck:root` task and is a turbo input of
  `apps/api`'s `test`.
