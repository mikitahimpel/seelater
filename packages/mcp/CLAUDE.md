# CLAUDE.md — packages/mcp

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is
[apps/mcp](../../apps/mcp/CLAUDE.md).

MCP tools exposing the stash to Claude. The MCP server owns no data: it is another client of
`apps/api`.

| Package | Name | Contents |
|---|---|---|
| `tools-links/` | `@stash/mcp-tools-links` | Save, search, list (filter by space), get (never marks seen), list spaces, update status |
| `tools-tabs/` | `@stash/mcp-tools-tabs` | List open tabs, mark a tab done, close a tab (Conflict on a view-only device) |
| `tools-digest/` | `@stash/mcp-tools-digest` | Latest digest |
| `auth/` | `@stash/mcp-auth` | OAuth 2.1 (`@cloudflare/workers-oauth-provider`): `oauth-provider` (provider per origin, bearer check on `/mcp`), `oauth-handler` (consent, web sign-in return), `authorize-pages`, `login-not-configured` (503 on `/authorize*`) |
| `platform/` | `@stash/mcp-platform` | Typed api client over the Service Binding |

- May depend on: `@stash/contracts-*` (`HttpApiClient` from `@stash/contracts-api`, schemas from
  `@stash/contracts-domain`), `@stash/mcp-*`, `@stash/config-*`, catalog packages. Never reach into
  backend. oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/workers.json`.
- Platform: `@stash/mcp-platform` is the only package touching Worker `env`; it exports a
  `./testing` layer with an in-memory handler. Tool packages depend on its client service only.
  `@stash/mcp-auth` never imports `cloudflare:workers`: the entry passes the bindings
  (`OAuthProvider.Bindings`).

## Rules

- A tool is a thin adapter: decode input, call the api client, shape the result. Business rules
  live in backend.
- Data the API lacks: add the endpoint in `packages/contracts/api` first.
- Keep tool names, descriptions and input schemas short and precise; the model reads them.

## Testing

Vitest with `@effect/vitest`: the tool layer plus `@stash/mcp-platform/testing`. Never call a real
API. `@stash/mcp-auth` is tested against a stub api and a stub MCP handler
(`auth/test/oauth-provider.test.ts`, with `auth/test/cloudflare-workers-stub.ts`). Its `./testing`
export (in-memory KV, OAuth client steps) is also used by the `apps/mcp` smoke test.
