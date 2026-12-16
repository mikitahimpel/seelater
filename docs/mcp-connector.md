# Connecting SeeLater to Claude (custom connector)

In Claude: **Settings → Connectors → Add custom connector**, paste `https://<domain>/mcp` (the web
app's **Connect** page → **Claude** shows it), leave OAuth client fields empty, **Connect**, sign in
with a passkey or Google. Signing in mints **Claude (MCP)** in **Settings → API tokens**.

Sign-in uses the web app's login, so `Mcp` must share the web origin: a stage with a custom domain
([deploy.md](deploy.md#custom-domain)) sets `MCP_ORIGIN` (OAuth issuer; resource `<origin>/mcp`) and
`WEB_ORIGIN` to `https://<domain>`. On any other origin `/authorize` answers 503.

## How OAuth works

MCP authorization (OAuth 2.1, PKCE). `Mcp` is authorization server and resource, on
`@cloudflare/workers-oauth-provider`, state in `OAUTH_KV`.

1. `/mcp` without a token: 401 with `WWW-Authenticate: Bearer
   resource_metadata="<origin>/.well-known/oauth-protected-resource/mcp"` (RFC 9728), then
   `/.well-known/oauth-authorization-server` (RFC 8414).
2. Claude registers at `/register` (RFC 7591; Client ID Metadata Documents are not enabled).
3. `/authorize` shows consent (**Deny** returns `access_denied`); **Continue** opens
   `/authorize/session`, which sends a browser without a web session to
   `/login?redirect=/authorize/session?state=…` and back.
4. It asks the api to mint the grant's token for that user over the `API` binding
   (`POST /internal/mcp-tokens/session`) and stores it encrypted in the grant's props; failure gives
   `server_error`, no grant. If the final redirect fails (forged or used `state`), the token is revoked.
5. `/token` gives an access token (1 hour) and a refresh token (30 days). Every `/mcp` request calls
   `apps/api` over `API` with the grant's api token; the MCP server owns no data.

### The connector's api token

- Each authorization mints its own user token **Claude (MCP)**: no device, acts only as the signing-in
  user, listed in **Settings → API tokens**. The api stores only its hash.
- Revoking it disconnects that client: the next `/mcp` request revokes the grant and answers 401
  `error="invalid_token"`. Removing the connector in Claude does not revoke it.
- The mint endpoint exists only on `Api`'s `InternalApi` entrypoint: it answers 404 on
  `stash-api.*.workers.dev` and through `/api/*`. Claude never signs anyone up (join with an invite
  first).

## Add the connector

Add once on claude.ai or Desktop; it appears in iOS. Enable SeeLater in a chat's tools menu. Claude Code:

```sh
claude mcp add --transport http seelater https://<domain>/mcp   # --scope user for every project
```

Then `/mcp`, `seelater`, **Authenticate**. Local dev `Mcp` (`http://localhost:8790/mcp`) cannot sign in.

## Tools

Registered by `apps/mcp/src/mcp-server.ts` from `packages/mcp/tools-*`; `apps/mcp/smoke/worker.test.ts`
checks the list. All are closed-world.

- `tools-links`: `save_link`, `search_links` (`hybrid` or `keyword`, up to 50), `list_links`
  (`recent` or `unseen`, cursor), `list_spaces`, `get_link`, `set_link_status` (`new`, `seen`, `done`;
  `archived` is taken as `done`).
- `tools-tabs`: `list_open_tabs`, `archive_tab` (save as a done link, close on its device),
  `close_tab_on_device` (destructive).
- `tools-digest`: `get_latest_digest`.

Closing a tab is a device command, run at the device's next command check.

## Troubleshooting

| Symptom | Cause, fix |
|---|---|
| Cannot connect, no sign-in page | URL lacks `/mcp`, or `MCP_ORIGIN` differs from it: check `curl -s https://<domain>/.well-known/oauth-authorization-server` (`issuer` = origin) and `.../oauth-protected-resource/mcp` (`resource` = `<origin>/mcp`), redeploy with the right `SEELATER_MCP_ORIGIN` |
| `/authorize` 503 | old `workers.dev` address, or a stage without a domain ([deploy.md](deploy.md#custom-domain)): add `https://<domain>/mcp` |
| Login says no SeeLater account | join with an invite in the web app, connect again |
| Consent page 400, or "could not be verified" | registration lost, redirect mismatch, or Client ID Metadata Document client: remove and add the connector |
| Asks to connect again, or tools vanish after a month | token revoked or refresh token expired: connect again |
| "could not issue a token", or every tool call fails | `API` binding or `Api` failed: `alchemy logs` for `Mcp` and `Api` |
| 404 for `Mcp-Session-Id` now and then | isolate recycled; the client initializes again |
| `RateLimited` | wait and retry |
