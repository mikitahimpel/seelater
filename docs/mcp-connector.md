# Connecting Stash to Claude (custom connector)

The web app's **Connect** page → **Claude** shows the MCP endpoint with a Copy button and turns to
**Connected ✓** on first use.

1. Copy the MCP URL: `https://<domain>/mcp` (the site's origin plus `/mcp`; `GET /api/connect/info`).
2. In Claude: **Settings → Connectors → Add custom connector**, paste it, leave OAuth client fields
   empty.
3. **Connect**, sign in with a passkey or Google.

There is no token to paste: signing in mints the token the connector uses, **Claude (MCP)** in
**Settings → API tokens**. Revoking it makes Claude sign in again. The rest is operator reference.

## Before you connect

Sign-in goes through the web app's own login, so the MCP server must share the web origin: a stage
with a custom domain ([deploy.md](deploy.md#custom-domain)). No client id, secret or allowlist.

| Env var | On `Mcp` as | Must be |
|---|---|---|
| `STASH_DOMAIN` (or committed `PROD_DOMAIN` on `prod`) | `MCP_ORIGIN` and `WEB_ORIGIN`, both `https://<domain>` | the hostname Claude reaches; `MCP_ORIGIN` is the OAuth issuer and sets the resource (`<origin>/mcp`) |

On any other origin (old `workers.dev` address after a move, stage without a domain, local dev)
metadata and the 401 challenge work but `/authorize` answers **503** with the address to use.
Connectors authorized there keep working until their refresh token runs out.

## How OAuth works

MCP authorization spec (OAuth 2.1, PKCE). The `Mcp` Worker is authorization server and protected
resource, on `@cloudflare/workers-oauth-provider` with state (clients, grants, tokens) in `OAUTH_KV`.
It keeps no credential of its own.

1. `/mcp` without a token: `401` with
   `WWW-Authenticate: Bearer resource_metadata="<origin>/.well-known/oauth-protected-resource/mcp"`.
2. Claude reads the protected resource metadata (RFC 9728), then
   `/.well-known/oauth-authorization-server` (RFC 8414).
3. Claude registers at `/register` (Dynamic Client Registration, RFC 7591). Client ID Metadata
   Documents are not enabled.
4. The browser opens `/authorize`, a consent page with the client's name and where access goes.
   **Deny** returns `access_denied`.
5. **Continue** opens `/authorize/session`, which sends a browser without a web session to
   `/login?redirect=/authorize/session?state=…` (passkey or Google) and back. All redirects in one
   browser, so it works in the Claude iOS in-app sheet. An existing session returns at once.
6. `/authorize/session` asks the api to mint the grant's token for that session's user over the `API`
   Service Binding (`POST /internal/mcp-tokens/session`) and stores it in the grant's props
   (encrypted by the provider). An unknown or expired session sends you to sign in again. If minting
   fails, Claude gets `server_error` and no grant is made.
7. The Worker completes the authorization and returns to Claude with a code. If that fails (forged
   or used `state`, another browser), the token just minted is revoked.
8. Claude exchanges the code at `/token` for an access token (1 hour) and a refresh token (30 days
   from sign-in, provider defaults), refreshing silently. After 30 days you sign in again.
9. Every `/mcp` request carries `Authorization: Bearer <access token>`; the Worker decrypts the
   grant's props and calls `apps/api` over the `API` binding with the grant's api token. The MCP
   server owns no data.

### The connector's api token

- Each authorization mints its own user token **Claude (MCP)**: no device, acts only as the user who
  signed in, listed in **Settings → API tokens**. The api stores only its hash; the plaintext exists
  only in the grant's encrypted props.
- **Revoking it** disconnects that client: the next `/mcp` request finds it rejected, the Worker
  revokes the grant and answers `401` with `error="invalid_token"`. Reconnecting mints a new token.
- Removing the connector in Claude does not revoke the token: revoke old ones in Settings.
- The mint endpoint exists only on `Api`'s `InternalApi` entrypoint (the `Mcp` `API` binding), which
  cannot be reached from the internet: `POST /internal/mcp-tokens/session` answers 404 on
  `stash-api.*.workers.dev` and through the web Worker's `/api/*` proxy. The token is for the user of
  the session cookie the browser sent; Claude never signs anyone up (join with an invite first).

Check the metadata without signing in:

```sh
curl -s https://<domain>/.well-known/oauth-authorization-server
curl -s https://<domain>/.well-known/oauth-protected-resource/mcp
```

`issuer` must equal your origin, `resource` must equal `<origin>/mcp`.

## Add the connector

Custom connectors belong to your Claude account: add Stash once on claude.ai or Desktop and it
appears in the iOS app (on Team and Enterprise an owner adds it first). After **Connect**, approve
the consent page and sign in, then enable Stash from a chat's tools menu.

### Claude Code

```sh
claude mcp add --transport http stash https://<domain>/mcp
```

Add `--scope user` for every project. Then `/mcp`, pick `stash`, **Authenticate** (browser consent
and sign-in on a loopback redirect, so the consent page warns about an app on your computer).
`claude mcp list` shows the state.

### Local dev

`pnpm dev:api` also runs `Mcp` at `http://localhost:8790/mcp` (`STASH_MCP_PORT`). Metadata and the
401 challenge work, but `/authorize` answers 503 (no shared origin). Test sign-in on a deployed
stage with a domain.

## Tools

Registered by `apps/mcp/src/mcp-server.ts` from `packages/mcp/tools-*`; `apps/mcp/smoke/worker.test.ts`
checks the same list in `tools/list`.

| Tool | Package | What it does | Annotations |
|---|---|---|---|
| `save_link` | `tools-links` | Save a URL (optional title, tags); tags, type, summary added in the background | not read-only |
| `search_links` | `tools-links` | Search by meaning and keywords (`hybrid` or `keyword`), filter by type, status, tag, space; up to 50 hits | read-only |
| `list_links` | `tools-links` | Newest first, all (`recent`) or `unseen`, filter by tag, type, status, space, with a cursor | read-only |
| `list_spaces` | `tools-links` | Browser spaces (Zen workspaces, tab groups) that hold links, with counts | read-only |
| `get_link` | `tools-links` | One link by id with summary, tags, status, space | read-only |
| `set_link_status` | `tools-links` | Mark `new`, `seen` or `done` (an old client's `archived` is taken as `done`, also in `status` filters) | idempotent, not destructive |
| `list_open_tabs` | `tools-tabs` | Tabs each device last reported, optionally one device | read-only |
| `archive_tab` | `tools-tabs` | Save an open tab as a done link, then close it on its device | not destructive |
| `close_tab_on_device` | `tools-tabs` | Close every tab with a URL on a device, without saving | **destructive** |
| `get_latest_digest` | `tools-digest` | Latest digest: totals, top tags, highlights | read-only |

Every tool is closed-world (touches only your stash). Closing a tab is queued as a device command;
the device closes it at its next command check.

## Troubleshooting

| Symptom | Likely cause | Check or fix |
|---|---|---|
| Claude cannot connect, or never opens a sign-in page | URL lacks `/mcp`, or `MCP_ORIGIN` differs from the URL (host, `http` vs `https`, trailing path) | Use `<origin>/mcp`; run the two `curl`s above (`issuer`, `resource` must match); redeploy with the right `STASH_MCP_ORIGIN` |
| `/authorize` 503 "Sign in on Stash's own address" | Connector added with the old `workers.dev` address | Remove it and add `https://<domain>/mcp` |
| `/authorize` 503 "Signing in from Claude needs the site's own domain" | Stage has no custom domain | Deploy with `STASH_DOMAIN` ([deploy.md](deploy.md#custom-domain)) |
| Login page says the account has no Stash account | Claude never signs anyone up | Join with an invite link in the web app, then connect again |
| Consent page says the request is invalid (400) | Client registration lost (KV cleared, other stage) or redirect mismatch | Remove the connector and add it again |
| "This app could not be verified." | Client sent a Client ID Metadata Document URL (not enabled) | Use a client with Dynamic Client Registration (claude.ai, Desktop, Claude Code) |
| Claude asks to connect again after it worked | **Claude (MCP)** token revoked, or grant predates per-grant tokens | Connect again |
| Sign-in ends with "Stash could not issue a token" | `API` Service Binding or `Api` Worker failed | `alchemy logs` for `Mcp` and `Api` |
| Connected, but every tool call fails with an internal error | `API` Service Binding broken | `alchemy logs` for `Mcp` and `Api` |
| Tools disappear after about a month | Refresh token expired (30 days) | **Settings → Connectors → Stash → Connect**, or `/mcp` → **Authenticate** |
| A client gets `404` for its `Mcp-Session-Id` now and then | Isolate recycled; older protocol revisions keep sessions in memory | Nothing: the client initializes again. Revision `2026-07-28` is sessionless |
| `save_link` or `archive_tab` reports `RateLimited` | Saving is rate limited by the api | Wait and retry |
