# Deploying SeeLater

Cloudflare, with Alchemy, from the root [`alchemy.run.ts`](../alchemy.run.ts). Stage `prod` is
served on `app.seelater.link` ([Custom domain](#custom-domain)); the former `stash.mikitahimpel.com`
stays attached ([Former domain](#former-domain)). Other stages stay on `*.workers.dev` unless
`SEELATER_DOMAIN` is set. Stack and config table: [alchemy.md](alchemy.md).

## Credentials

Proton Pass vault `SeeLater` only (root `CLAUDE.md` → Secrets). Copy [`.env.example`](../.env.example)
to `.env` (gitignored, references only):

```sh
CLOUDFLARE_API_TOKEN=pass://SeeLater/Cloudflare/api_token
CLOUDFLARE_ACCOUNT_ID=pass://SeeLater/Cloudflare/account_id
ANTHROPIC_API_KEY=pass://SeeLater/Anthropic/api_key
```

That is all `prod` needs. Optional:

| Env var | When unset |
|---|---|
| `OWNER_EMAIL` | no owner sign-in. Never committed. [The owner's first sign-in](#the-owners-first-sign-in) |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | button hidden, `/api/auth/google/*` answers 503 `NotConfigured`; passkeys work. [Google sign-in](#google-sign-in) |
| `APPLE_TEAM_ID` | `/.well-known/apple-app-site-association` answers 404 (iPhone app has no passkeys). `APPLE_BUNDLE_ID` overrides `link.seelater.ios`. [apps/ios/README.md](../apps/ios/README.md) |
| `ANTHROPIC_API_KEY` | enrichment consumer fails each message, queue retries |
| `SEELATER_DOMAIN` | `prod` uses `PROD_DOMAIN`; other stages none. Empty keeps `workers.dev` |
| `LANDING_DOMAIN` | `prod` serves the apex `seelater.link`; others none. [The landing page](#the-landing-page) |

## Deploy

```sh
nix run .#deploy                 # from origin/main
nix run .#deploy -- --plan       # only Alchemy's plan
nix run .#deploy -- <git ref>    # another commit
```

[`release/deploy.sh`](../release/deploy.sh) loads `.env` through `pp run`, refuses a commit whose CI
has not passed, deploys from a clean checkout of it, then runs `check:live`
([below](#check-a-deploy)) on the web origin and MCP URL and expects 200 from the landing page. The
deploy step alone:

```sh
PROTON_PASS_AGENT_REASON="seelater deploy" \
  pp run --env-file .env -- pnpm exec alchemy deploy --stage prod --yes
```

- Never pass `--env-file` to `alchemy` itself ([alchemy.md](alchemy.md#what-needs-real-credentials)).
- `alchemy plan --stage prod` previews; an unchanged stack plans `no changes`.
- Prints `url` (api `workers.dev`), `mcpUrl`, `webUrl` (connector URL `<mcpUrl>/mcp`).

## The owner's first sign-in

A new deploy has the user `owner` and no way to sign in as them. Set `OWNER_EMAIL` to the owner's
Google address and deploy with [Google sign-in](#google-sign-in) on. While the owner has no passkey
and no Google account, the first Google sign-in with a verified address equal to `OWNER_EMAIL`
(case-insensitive) becomes the owner's Google account; the address is not read again. Then add a
passkey in Settings → Account. Without `OWNER_EMAIL`, an uninvited Google account is refused.

## What gets created

Workers are `stash-<role>` on `prod`, `stash-<role>-<stage>` elsewhere; `prod` pins storage names
in `PROD_NAMES` ([State](#state)).

| Logical id | Resource | Notes |
|---|---|---|
| `Api` | Worker `stash-api` | `fetch`, `queue`, `scheduled`. Crons `0 3 * * *`, `0 6 * * 1`, `0 * * * *` (UTC) |
| `Mcp` | Worker `stash-mcp` | Service Binding `API` → `stash-api`. With a domain, reached through `Web`; keeps its `workers.dev` address for old connectors |
| `Web` | Worker `stash-web` | Static Assets with SPA fallback, plus `apps/web/src/web-worker.ts` first for every path but `/assets/*` and `/downloads/*`: forwards `/api` and `/api/*` to `stash-api` (binding `API`, prefix stripped), answers `/.well-known/apple-app-site-association`. With a domain: also the custom domain, binding `MCP` → `stash-mcp`, old-address redirect |
| `Database` | D1 | `apps/api/migrations` applied every deploy (`__alchemy_migrations`) |
| `EnrichmentQueue`, `EnrichmentConsumer` | Queue | into `Api`'s `queue()` (batch 10, max wait 1 s) |
| `Vectors`, `Blobs`, `Kv`, `OAuthState`, `AI` | Vectorize (1024, cosine), R2, KV (rate limits), KV (mcp OAuth state), Workers AI | Vectorize and AI deploy only |
| `Landing` | Worker `stash-landing` | Static Assets only. [The landing page](#the-landing-page) |

`Mcp` has no secrets: each Claude sign-in mints its own api token
([mcp-connector.md](mcp-connector.md#the-connectors-api-token)). Vars per Worker: [alchemy.md](alchemy.md).

### Same-origin api

`*.workers.dev` is on the Public Suffix List, so web and api there are different sites and Safari
blocks the api's cookie. The web origin therefore serves the api under `/api` (prefix stripped). The
api keeps its root paths for the extension, Shortcut, mac-agent and mcp (API tokens). The session
cookie (`Secure; HttpOnly; SameSite=Lax; Path=/`, no `Domain`) is first-party on the web origin.
`VITE_API_BASE_URL` defaults to `/api`; `pnpm dev:web` proxies it the same way.

## Custom domain

A stage with a domain (`SEELATER_DOMAIN`, by default only `prod`) serves everything on one hostname:
the SPA at `/`, the api at `/api/*` (`stash-web`'s `API` binding; `/api/events` is a WebSocket), and
the MCP server at `/mcp`, `/authorize*`, `/token`, `/register` and
`/.well-known/oauth-{authorization-server,protected-resource*}` (the `MCP` binding).

- Attached by the `domain` prop on `Web`; the zone must be active in the deploy's account.
- `Web` proxies the MCP paths with the URL unchanged, so issuer, endpoints and resource all name
  `https://<domain>`; the SPA has no route there (`apps/web/smoke/web-worker.test.ts`).
- Origins derive from the domain: `WEB_ORIGIN` (CORS, and the only `Origin` accepted for the
  `/api/events` WebSocket), `MCP_ORIGIN`, and `STASH_WEB_ORIGIN` baked into the extension `.xpi`. The
  session cookie is host-only: everyone signs in again after a move.

### Old `workers.dev` addresses

- `stash-web.<sub>.workers.dev/<page>`: `GET`/`HEAD` answers 301 to `https://<domain>/<page>`; `/api/*`,
  `/assets/*`, `/downloads/*` are still served.
- `stash-mcp.<sub>.workers.dev`: still served with itself as issuer and resource
  (`MCP_LEGACY_ORIGINS`); `/authorize` answers 503 with the new URL. `stash-api` is unchanged.
- When nothing calls them, set `workersDev: false` on the Workers.

### Former domain

`stash.mikitahimpel.com` stays attached to `Web` (`PROD_FORMER_DOMAINS` in `alchemy.run.ts`, passed
as `STASH_FORMER_HOSTS`):

- Page `GET`/`HEAD`: 301 to the same path and query on `https://app.seelater.link`.
- `/api/*` and `/.well-known/apple-app-site-association`: still served.
- `/mcp` and OAuth paths: served by `Mcp` with the former origin as issuer; sign-in answers 503.

Cookies and passkeys belong to a host: sign in again, reinstall the extension and Mac agent from
the new site, re-copy the Shortcut URL, re-add the connector.

### Deploy token permissions

For a custom domain, `CLOUDFLARE_API_TOKEN` needs, scoped to the domain's zone, **Zone → Zone: Read**
and **Zone → Workers Routes: Edit** (no DNS or SSL; not tried against the account). Without them the
deploy fails at `Web` with an authentication error while `Api` and `Mcp` may already carry the new
origins: check the token with `alchemy plan --stage prod` first.

## The landing page

`Landing` is a `StaticSite` that builds `apps/landing` and uploads `dist/` as the assets-only Worker
`stash-landing`. `prod` serves the apex `https://seelater.link` (`LANDING_DOMAIN`); other stages
`https://stash-landing-<stage>.<sub>.workers.dev`; `alchemy dev` `http://localhost:8792`.

Before the first deploy with it: the zone `seelater.link` is active in the account, the token has the
[custom domain permissions](#deploy-token-permissions) on it, and the apex has no DNS record (a
parking page blocks the custom domain).

Check after a deploy: `https://seelater.link/` answers 200, every Sign in link goes to
`https://app.seelater.link`, nothing loads from another origin. Locally:
`pnpm --filter @seelater/landing dev` (port 5174) or `screenshots <dir>`
([apps/landing/CLAUDE.md](../apps/landing/CLAUDE.md)).

## State

`prod` keeps Alchemy state in the D1 database `stash-alchemy-state` of the same account, through
[`alchemy-d1-state.ts`](../alchemy-d1-state.ts) (Cloudflare REST API, the deploy token). The first
deploy creates it; `alchemy destroy` keeps it. Any checkout can deploy, plan or destroy `prod`.
Other stages keep state in `.alchemy/state/seelater/<stage>/`. The rows hold the account id and Worker
secrets in plaintext: never share them. `Cloudflare.state()` is not used (it needs Secrets Store
access the token lacks). `PROD_NAMES` lets a deploy adopt existing resources by name. There is no CI
deploy job.

## Check a deploy

`W` is the web URL, `M` the MCP origin (same as `W` with a domain).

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

`pnpm --filter @seelater/web check:live` (`packages/web/checks/src/live-session/live-session-check.ts`)
checks the web origin:

- `/api/auth/providers` answers; no bundled asset names a `stash-api.` origin.
- It seeds a synthetic session into the prod D1 `sessions` table, checks a cookie jar sends the
  logout `Set-Cookie` attributes back on `/api/auth/me` (200), and opens `/api/events` with
  `Origin: <SEELATER_WEB_URL>` (`stream.ready`, `pong`; no session 401; another origin 403). It
  changes no link, then deletes its rows.

```sh
PROTON_PASS_AGENT_REASON="seelater live session check" pp run --env-file .env -- env \
  SEELATER_WEB_URL=https://<domain> \
  SEELATER_MCP_URL=https://<domain>/mcp \
  SEELATER_OLD_WEB_URL=https://stash-web.<sub>.workers.dev \
  SEELATER_D1_DATABASE=<PROD_NAMES.Database in alchemy.run.ts> \
  pnpm --filter @seelater/web check:live
```

Optional `SEELATER_MCP_URL` adds an OAuth discovery check (issuer, resource) and a 401 without token;
`SEELATER_OLD_WEB_URL` adds a 301 on a page `GET` and `/api` still served. Omit both without a domain.

`{"google":true}` says both Google values are bound; Google itself is checked by
[signing in](#sign-in-end-to-end-manual). MCP: [Check the MCP login](#check-the-mcp-login).

Applied D1 migrations (database id: `attr.databaseId` in `.alchemy/state/seelater/prod/Database.json`):

```sh
PROTON_PASS_AGENT_REASON="seelater d1 check" pp run --env-file .env -- sh -c 'curl -s \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" -H "content-type: application/json" \
  "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/d1/database/<database id>/query" \
  -d "{\"sql\":\"SELECT name, applied_at FROM __alchemy_migrations ORDER BY id\"}"'
```

## Google sign-in

An OAuth web application client in Google Cloud (APIs & Services → Credentials), scopes `openid` and
`email`. Authorized JavaScript origin `https://app.seelater.link`; redirect URI
`https://app.seelater.link/api/auth/google/callback` (also serves Claude MCP). Another stage or domain
registers `https://<domain>/api/auth/google/callback`. Store id and secret in Proton Pass item `Google`
(`CLIENT_ID`, `CLIENT_SECRET`) and deploy.

Passkeys need no setup. Their RP id is the host of `WEB_ORIGIN`, so a passkey works only on the host
that made it.

### Check the MCP login

Register a throwaway client (Dynamic Client Registration), open the consent page and approve it;
without a web session it redirects to the web login page:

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

### Sign in end to end (manual)

1. Web: **Continue with Google**, add a passkey in Settings → Account, sign out, sign in with it.
2. MCP: add `https://<domain>/mcp` in Claude ([mcp-connector.md](mcp-connector.md)), sign in, then
   ask Claude to search or save a link (a **Claude (MCP)** token appears in Settings → API tokens).

## Tear down

`PROTON_PASS_AGENT_REASON="seelater destroy" pp run --env-file .env -- pnpm exec alchemy destroy --stage prod`
deletes exactly the stage's resources, including D1 data, R2 and Vectorize.
