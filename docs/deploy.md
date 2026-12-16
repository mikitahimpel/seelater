# Deploying Stash

Deploys to Cloudflare with Alchemy from the root [`alchemy.run.ts`](../alchemy.run.ts). Stage
`prod` is served on **`app.seelater.link`** ([Custom domain](#custom-domain)); its former domain
`stash.mikitahimpel.com` stays attached and redirects pages ([Former domain](#former-domain)). Any
other stage stays on `*.workers.dev` unless `STASH_DOMAIN` is set. Stack, local dev and the config
table: [alchemy.md](alchemy.md).

## Credentials

Only Proton Pass holds them (vault `Stash`, root `CLAUDE.md` → Secrets). Copy
[`.env.example`](../.env.example) to `.env` (gitignored, references only):

```sh
CLOUDFLARE_API_TOKEN=pass://Stash/Cloudflare/api_token
CLOUDFLARE_ACCOUNT_ID=pass://Stash/Cloudflare/account_id
ANTHROPIC_API_KEY=pass://Stash/Anthropic/api_key
```

That is all stage `prod` needs. Optional:

| Env var | When unset |
|---|---|
| `OWNER_EMAIL` | no owner sign-in on a new deploy. Personal: your own `.env` or shell, never committed. See [The owner's first sign-in](#the-owners-first-sign-in) |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` (secret) | no Sign in with Google: button hidden, `/api/auth/google/*` answers **503** `NotConfigured`. Passkeys work. See [Google sign-in](#google-sign-in) |
| `APPLE_TEAM_ID` | `/.well-known/apple-app-site-association` answers **404**, so the iPhone app cannot use the site's passkeys. From `pass://Stash/Apple/APPLE_TEAM_ID` through `.env`, never committed. `APPLE_BUNDLE_ID` overrides the bundle id (default `link.seelater.ios`). See [apps/ios/README.md](../apps/ios/README.md) |
| `ANTHROPIC_API_KEY` (secret) | the enrichment consumer fails each message and the queue retries |
| `STASH_DOMAIN` | `prod` uses `PROD_DOMAIN` in [`alchemy.run.ts`](../alchemy.run.ts); other stages have none. Set it empty to keep a stage on `workers.dev` |
| `STASH_WEB_ORIGIN`, `STASH_MCP_ORIGIN` | read only without a domain, then derived: `https://stash-web.<subdomain>.workers.dev`, `https://stash-mcp.<subdomain>.workers.dev`. With a domain both are `https://<domain>` |
| `CLOUDFLARE_WORKERS_SUBDOMAIN` | read once from the Cloudflare API |
| `LANDING_DOMAIN` | `prod` serves the landing page on the apex `seelater.link` (`LANDING_DOMAIN` in `alchemy.run.ts`); other stages have none. Empty keeps it on `workers.dev`. See [The landing page](#the-landing-page) |

The account id is never written to the repo; it reaches Alchemy only through `pp run`.

## Deploy

```sh
nix run .#deploy                 # from origin/main
nix run .#deploy -- --plan       # only Alchemy's plan
nix run .#deploy -- <git ref>    # another commit
```

[`release/deploy.sh`](../release/deploy.sh) loads `.env` through `pp run`, refuses a commit whose CI
has not passed, deploys from a clean checkout of it (never the working copy), then runs
`check:live` ([below](#check-a-deploy)) on the web origin and MCP URL and expects 200 from the
landing page. The deploy step alone:

```sh
PROTON_PASS_AGENT_REASON="stash deploy" \
  pp run --env-file .env -- pnpm exec alchemy deploy --stage prod --yes
```

- Never pass `--env-file` to `alchemy` itself ([alchemy.md](alchemy.md#what-needs-real-credentials)).
- `alchemy plan --stage prod` previews. Redeploying an unchanged stack plans `no changes`.
- The deploy prints `url` (the api's `workers.dev` address), `mcpUrl` and `webUrl`. With a domain
  the last two are `https://<domain>` (connector URL `<mcpUrl>/mcp`).

## The owner's first sign-in

A new deploy has the user `owner` (created by migrations) and no way to sign in as them. Set
`OWNER_EMAIL` to the owner's Google address (own `.env` or shell, never committed) and deploy with
[Google sign-in](#google-sign-in) on. While the owner has neither a passkey nor a Google account,
the first Google sign-in with a verified address equal to `OWNER_EMAIL` (case-insensitive) becomes
the owner's Google account. After that the address is not read again and nothing can claim the
owner. Add a passkey in Settings → Account (a broken Google client would otherwise lock the owner
out). Without `OWNER_EMAIL`, an uninvited Google account is refused, the owner's too.

## What gets created

Workers are `stash-<role>` on `prod` and `stash-<role>-<stage>` elsewhere. Other stages get
Alchemy's derived storage names (`stash-<LogicalId>-<stage>-<hash>`); `prod` pins them in
`PROD_NAMES` ([State](#state)).

| Logical id | Cloudflare resource | Notes |
|---|---|---|
| `Api` | Worker `stash-api` | `fetch`, `queue`, `scheduled`. Crons `0 3 * * *`, `0 6 * * 1`, `0 * * * *` (UTC) |
| `Mcp` | Worker `stash-mcp` | Service Binding `API` → `stash-api`. With a domain it is reached through `Web` and keeps its `workers.dev` address for old connectors |
| `Web` | Worker `stash-web` | Static Assets with SPA fallback, plus a Worker (`apps/web/src/web-worker.ts`) running first for every path but `/assets/*` and `/downloads/*`: forwards `/api` and `/api/*` to `stash-api` (Service Binding `API`, prefix stripped), answers `/.well-known/apple-app-site-association` from `APPLE_TEAM_ID` (404 without it). With a domain it also holds the custom domain, the binding `MCP` → `stash-mcp` and the old-address redirect |
| n/a | Custom domain on `Web` | with a domain only; Cloudflare creates DNS record and certificate |
| `Database` | D1 | `apps/api/migrations` applied every deploy, tracked in `__alchemy_migrations` |
| `EnrichmentQueue` | Queue | producer on `Api` |
| `EnrichmentConsumer` | Queue consumer | into `Api`'s `queue()` (batch 10, max wait 1 s) |
| `Vectors` | Vectorize | 1024 dims, cosine (`@cf/baai/bge-m3`). Deploy only |
| `Blobs` | R2 | page text and transcripts |
| `Kv` | KV | api save rate limits |
| `OAuthState` | KV | mcp OAuth clients, grants, tokens |
| n/a | Workers AI binding `AI` on `Api` | deploy only |
| `Landing` | Worker `stash-landing` | `apps/landing`: Static Assets only. See [The landing page](#the-landing-page) |
| n/a | Custom domain on `Landing` | with a landing domain only |

### Same-origin api

`*.workers.dev` is on the Public Suffix List, so `stash-web.<sub>.workers.dev` and
`stash-api.<sub>.workers.dev` are different sites: Safari blocks the api's session cookie as
third-party and `SameSite=Lax` is not sent on cross-site `fetch`. So the web origin serves the api
under `/api` (Service Binding, prefix stripped: `/api/auth/me` reaches `/auth/me`). The api keeps
its root paths for the extension, Shortcut, mac-agent and mcp, which call `stash-api` directly with
API tokens. The session cookie (`Secure; HttpOnly; SameSite=Lax; Path=/`, no `Domain`) is
first-party on the web origin. The build needs no api URL (`VITE_API_BASE_URL` defaults to `/api`);
`pnpm dev:web` proxies `/api` the same way. The api's CORS for `WEB_ORIGIN` matters only for a SPA
built with a cross-origin `VITE_API_BASE_URL`.

Bindings and vars:

- `Api`: vars `WEB_ORIGIN`, `MCP_ORIGIN`, `OWNER_EMAIL`, `GOOGLE_CLIENT_ID` (when set),
  `SMOKE_ROUTES=off`; secrets `ANTHROPIC_API_KEY`, `GOOGLE_CLIENT_SECRET` (when set).
- `Mcp`: `MCP_ORIGIN`, `WEB_ORIGIN`, `MCP_LEGACY_ORIGINS` (with a domain); its `API` binding targets
  `Api`'s `InternalApi` entrypoint. No secrets: each Claude sign-in mints its own api token
  ([mcp-connector.md](mcp-connector.md#the-connectors-api-token)).

The account's `workers.dev` subdomain is read, never changed.

## Custom domain

A stage with a domain (`STASH_DOMAIN`, by default only `prod`) is served on one hostname:

| URL | Served by |
|---|---|
| `https://<domain>/` | the SPA (`stash-web`) |
| `https://<domain>/api/*` | the api, through `stash-web`'s `API` binding (`/api/events` is a WebSocket) |
| `https://<domain>/mcp` | the MCP server, through the `MCP` binding |
| `/authorize*`, `/token`, `/register`, `/.well-known/oauth-authorization-server`, `/.well-known/oauth-protected-resource*` | MCP OAuth endpoints and discovery, the same way |

- **Attached** through Alchemy's `domain` prop on `Web`: it looks the zone up by name, attaches the
  hostname, and Cloudflare creates the proxied DNS record and certificate. The zone must be active
  in the deploy's account.
- **MCP shares the host** by `Web` proxying the MCP paths to `stash-mcp` over a Service Binding with
  the URL unchanged (no zone routes, no extra token permission, tested in
  `apps/web/smoke/web-worker.test.ts`), so the OAuth issuer, endpoints and resource all name
  `https://<domain>`. The SPA has no route under `/mcp`, `/authorize`, `/token`, `/register` or
  `/.well-known/` (the same test checks it).
- **Origins** derive from the domain: `WEB_ORIGIN` on the api (CORS, and the only `Origin` accepted
  for a cookie-authenticated `/api/events` WebSocket), `MCP_ORIGIN` on api and mcp, and
  `STASH_WEB_ORIGIN` of the web build, baked into the extension `.xpi` the site serves. Connect
  guides use the page's own origin. The session cookie is host-only: **everyone signs in again
  after a move**.

### Old `workers.dev` addresses

| Old address | After the move |
|---|---|
| `stash-web.<sub>.workers.dev/<page>` | `GET`/`HEAD` answers **301** to `https://<domain>/<page>`, path and query kept |
| `stash-web.<sub>.workers.dev/api/*` | still served, any method, no redirect (paired extension, Mac agent, token Shortcut) |
| `stash-web.<sub>.workers.dev/assets/*`, `/downloads/*` | still served |
| `stash-mcp.<sub>.workers.dev` | still served with itself as issuer and resource (`MCP_LEGACY_ORIGINS`), so old connectors keep their grant. `/authorize` answers **503** with the new URL: add the connector again once the grant runs out |
| `stash-api.<sub>.workers.dev` | unchanged |

### Former domain

`stash.mikitahimpel.com` stays attached to `Web` as an alias (`PROD_FORMER_DOMAINS` in
`alchemy.run.ts`, passed as `STASH_FORMER_HOSTS`):

| On the former domain | Answer |
|---|---|
| a page (`GET`, `HEAD`) | **301** to the same path and query on `https://app.seelater.link` |
| `/api/*` | still served, any method |
| `/mcp` and OAuth paths | still served by `Mcp` with the former origin as issuer and resource (`MCP_LEGACY_ORIGINS`); sign-in answers **503** |
| `/.well-known/apple-app-site-association` | still answered, no redirect |

Cookies and passkeys belong to a host: everyone signs in again on the new domain with Google and
adds a passkey. Only a page `GET`/`HEAD` is redirected (a redirect drops `Authorization` and turns
a `POST` into a `GET`). To move a client: install the extension from the new site, run the Mac
installer command from the new site's Settings, re-copy the Shortcut URL, add
`https://<domain>/mcp` in Claude and remove the old connector. When nothing calls the old
addresses, turn them off with `workersDev: false` on the Workers.

### Deploy token permissions

For a custom domain, `CLOUDFLARE_API_TOKEN` needs, scoped to the domain's zone:

- **Zone → Zone: Read** (Alchemy finds the zone by name).
- **Zone → Workers Routes: Edit** (adding a custom domain to a Worker, for every affected zone).

It needs no DNS: Edit and no SSL and Certificates: Edit. The list comes from Alchemy's source and
Cloudflare's docs and was not tried against the account.

Without them the deploy fails at `Web` with an authentication error. `Api` and `Mcp` may already
carry the new origins while the site answers only on `workers.dev`: the live stream is refused (the
api accepts the WebSocket only from `WEB_ORIGIN`) and the Connect page shows the new connector URL,
until a redeploy with the fixed token completes. Run `alchemy plan --stage prod` and check the token
first.

## The landing page

`apps/landing` is its own resource, `Landing` in `alchemy.run.ts`: a `StaticSite` that runs
`pnpm run build` in `apps/landing` and uploads `dist/` as the assets-only Worker `stash-landing`
(no Worker code, bindings or cookies). It only links to `https://app.seelater.link`. A deploy
rebuilds it when a file in `apps/landing` or the lockfile changes.

| Stage | Served on |
|---|---|
| `prod` | apex `https://seelater.link` (`LANDING_DOMAIN`) plus its `workers.dev` address |
| any other | `https://stash-landing-<stage>.<sub>.workers.dev`, unless `LANDING_DOMAIN` names a hostname |
| `alchemy dev` | `http://localhost:8792` (`STASH_LANDING_PORT`), built once like `Web` |

Before the first deploy with it:

- The zone `seelater.link` must be active in the deploy's account (the apex is attached like the
  app's hostname, see [Custom domain](#custom-domain)).
- `CLOUDFLARE_API_TOKEN` needs the [custom domain permissions](#deploy-token-permissions) on that
  zone too.
- An existing DNS record on the apex (a registrar parking page) blocks the custom domain: remove it.

Check after a deploy: `https://seelater.link/` answers 200, every Sign in link goes to
`https://app.seelater.link`, and the page loads nothing from another origin.

Locally: `pnpm --filter @stash/landing dev` (Vite, port 5174), or `build` then `preview`.
Screenshots (desktop and phone, light and dark): `pnpm --filter @stash/landing screenshots <dir>`
after a build ([apps/landing/CLAUDE.md](../apps/landing/CLAUDE.md)).

## State

Stage `prod` keeps Alchemy state in the D1 database **`stash-alchemy-state`** of the same account.
[`alchemy-d1-state.ts`](../alchemy-d1-state.ts) is a state store over the Cloudflare REST API with
the deploy's `CLOUDFLARE_API_TOKEN`. The first deploy creates the database; it is not part of the
stack, so `alchemy destroy` keeps it. Any checkout can deploy, plan or destroy `prod`. Other stages
keep local state in `.alchemy/state/stash/<stage>/` (gitignored).

The rows hold the account id and **Worker secrets in plaintext**, like the local store: never paste
or share them. Anyone with the deploy token can already read them.

Alchemy's `Cloudflare.state()` is not used: it keeps its token and key in the account's Secrets
Store, which the deploy token cannot access, and the account's `alchemy-state-store` runs version 7
while the pinned beta.84 expects 5. To switch, give the token **Secrets Store: Edit** and use
`Cloudflare.state({ name: "stash" })`.

`PROD_NAMES` pins the prod storage names, so a deploy adopts the existing resources by name even
with empty state. Every provider adopts by name (D1, Queue and KV by name or title, R2 and Vectorize
with a `get`); Workers have fixed names and Alchemy's ownership tags.

There is no CI deploy job (it would need the Cloudflare and Anthropic secrets in CI).

## Check a deploy

`W` is the web URL (`https://<domain>`, or `https://stash-web.<sub>.workers.dev` without a domain),
`M` the MCP origin (same as `W` with a domain, else `https://stash-mcp.<sub>.workers.dev`).

```sh
curl -sf https://stash-api.<sub>.workers.dev/health                                      # {"status":"ok"}
curl -s -o /dev/null -w '%{http_code}\n' https://stash-api.<sub>.workers.dev/links       # 401
curl -s -o /dev/null -w '%{http_code} %{content_type}\n' $W/                             # 200 text/html
curl -s $M/.well-known/oauth-authorization-server                                        # issuer = $M
curl -s $M/.well-known/oauth-protected-resource/mcp                                      # resource = $M/mcp
curl -s -o /dev/null -w '%{http_code}\n' -X POST $M/mcp                                  # 401
curl -s https://stash-api.<sub>.workers.dev/auth/providers                               # {"google":true}
curl -s $W/api/auth/providers                                                            # same, via the web Worker
```

After a move, the old addresses:

```sh
O=https://stash-web.<sub>.workers.dev
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' "$O/links?q=x"   # 301 https://<domain>/links?q=x
curl -sf $O/api/health                                                    # {"status":"ok"}, no redirect
curl -s https://stash-mcp.<sub>.workers.dev/.well-known/oauth-authorization-server   # issuer = old mcp origin
```

`pnpm --filter @stash/web check:live` (`packages/web/checks/src/live-session/live-session-check.ts`)
checks the web origin with scripted requests:

- `/api/auth/providers` answers, and no bundled asset names a `stash-api.` origin.
- It seeds a synthetic session (only the hash of a random token) into the prod D1 `sessions` table
  with the deploy credentials, takes the cookie attributes from the `Set-Cookie` of
  `/api/auth/logout`, and checks an RFC 6265 cookie jar sends it back on `/api/auth/me` (200).
- With that session it opens `/api/events` (WebSocket to the `LinkEvents` Durable Object) with
  `Origin: <STASH_WEB_URL>` and expects `stream.ready` and a `pong` for its `ping`; without a
  session 401; another origin 403.
- It changes no link, then logs out and deletes the rows. No route is added to prod.

```sh
PROTON_PASS_AGENT_REASON="stash live session check" pp run --env-file .env -- env \
  STASH_WEB_URL=https://<domain> \
  STASH_MCP_URL=https://<domain>/mcp \
  STASH_OLD_WEB_URL=https://stash-web.<sub>.workers.dev \
  STASH_D1_DATABASE=<PROD_NAMES.Database in alchemy.run.ts> \
  pnpm --filter @stash/web check:live
```

`STASH_WEB_URL` is the served address. The optional `STASH_MCP_URL` adds: OAuth discovery on its
host names that host as issuer and the URL as resource, and the endpoint answers 401 without a
token. `STASH_OLD_WEB_URL` adds: a page `GET` there answers 301 to the same path on
`STASH_WEB_URL`, and `/api` is still served. Leave both out on a stage without a domain.

`{"google":true}` says both Google values are bound; Google itself is checked by
[signing in](#sign-in-end-to-end-manual). MCP: [Check the MCP login](#check-the-mcp-login).

Applied D1 migrations (database id: `attr.databaseId` in `.alchemy/state/stash/prod/Database.json`):

```sh
PROTON_PASS_AGENT_REASON="stash d1 check" pp run --env-file .env -- sh -c 'curl -s \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" -H "content-type: application/json" \
  "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/d1/database/<database id>/query" \
  -d "{\"sql\":\"SELECT name, applied_at FROM __alchemy_migrations ORDER BY id\"}"'
```

## Google sign-in

An OAuth **web application** client in Google Cloud (APIs & Services → Credentials), scopes
`openid` and `email`:

| Field | Value |
|---|---|
| Authorized JavaScript origins | `https://app.seelater.link` |
| Authorized redirect URIs | `https://app.seelater.link/api/auth/google/callback` |

That one redirect URI also serves Claude (MCP): the MCP sign-in goes through the web login page on
the same host and returns to `/authorize/session`. Another stage or domain registers
`https://<domain>/api/auth/google/callback`. Store id and secret in Proton Pass item `Google`
(fields `CLIENT_ID`, `CLIENT_SECRET`, as `.env.example` references them) and deploy. Until then the
Google button stays hidden.

Passkeys need no setup. Their RP id is the host of `WEB_ORIGIN`, so a passkey works only on the host
that made it; passkeys from the former domain do not work on the new one (sign in with Google and
add one in Settings → Account).

### Check the MCP login

`/authorize` needs a registered client. Register a throwaway one (Dynamic Client Registration), open
the consent page and approve it: without a web session it redirects to the web login page. `M` is
`mcpUrl`:

```sh
M=https://<domain>; J=$(mktemp); R=http://localhost:9999/callback
CID=$(curl -s -X POST $M/register -H 'content-type: application/json' \
  -d "{\"client_name\":\"deploy-check\",\"redirect_uris\":[\"$R\"],\"token_endpoint_auth_method\":\"none\"}" \
  | node -pe 'JSON.parse(require("fs").readFileSync(0)).client_id')
CH=$(node -pe 'require("crypto").createHash("sha256").update("x".repeat(43)).digest("base64url")')
Q="response_type=code&client_id=$CID&redirect_uri=$R&code_challenge=$CH&code_challenge_method=S256&state=check"
H=$(curl -s -c $J -b $J "$M/authorize?$Q" | grep -o 'name="handle" value="[^"]*"' | cut -d'"' -f4)
S=$(curl -s -c $J -b $J -o /dev/null -w '%{redirect_url}' "$M/authorize?$Q" \
  --data-urlencode "handle=$H" -d decision=approve)
echo "$S"                                                  # https://<domain>/authorize/session?state=…
curl -s -c $J -b $J -o /dev/null -w '%{http_code} %{redirect_url}\n' "$S"   # to /login?redirect=…
```

On the old `workers.dev` MCP address `/authorize` answers 503 instead.

### Sign in end to end (manual)

1. **Web.** Open `https://<domain>`, press **Continue with Google** (or **Continue with passkey**).
   Add a passkey in Settings → Account, sign out, sign in with it.
2. **MCP.** Add `https://<domain>/mcp` as a custom connector in Claude
   ([mcp-connector.md](mcp-connector.md)): press **Continue** on `/authorize`, sign in on the web
   login page, and it returns to Claude.
3. **MCP tools.** The sign-in minted a **Claude (MCP)** token (Settings → API tokens). Ask Claude
   to search or save a link.

## Tear down

```sh
PROTON_PASS_AGENT_REASON="stash destroy" \
  pp run --env-file .env -- pnpm exec alchemy destroy --stage prod
```

Deletes exactly the resources in the stage's state, including the D1 data, R2 bucket and Vectorize
index. Nothing else on the account is touched.
