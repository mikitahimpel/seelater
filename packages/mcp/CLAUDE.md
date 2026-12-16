# CLAUDE.md — packages/mcp

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: [apps/mcp](../../apps/mcp/CLAUDE.md). The MCP
server owns no data; it is another client of `apps/api`.

| Dir | Name | Contents |
|---|---|---|
| `tools-links/` | `@seelater/mcp-tools-links` | save, search, list (by space), get (never marks seen), spaces, update status |
| `tools-tabs/` | `@seelater/mcp-tools-tabs` | list open tabs, mark done, close (Conflict on a view-only device) |
| `tools-digest/` | `@seelater/mcp-tools-digest` | latest digest |
| `auth/` | `@seelater/mcp-auth` | OAuth 2.1 (`@cloudflare/workers-oauth-provider`): `oauth-provider` (bearer check on `/mcp`), `oauth-handler`, `authorize-pages`, `login-not-configured` (503 on `/authorize*`) |
| `platform/` | `@seelater/mcp-platform` | typed api client over the Service Binding; `./testing` in-memory handler |

- Dependencies: `contracts-*` (`HttpApiClient`), `mcp-*`, `config-*`, catalog packages. Never
  backend.
- tsconfig `@seelater/config-tsconfig/workers.json`.
- Only `mcp-platform` touches Worker `env`; tool packages use its client service only.
  `mcp-auth` never imports `cloudflare:workers`: the entry passes the bindings.

## Rules

- A tool is a thin adapter: decode input, call the api client, shape the result. Business rules
  live in backend. Missing data: add the endpoint in `packages/contracts/api` first.
- Keep tool names, descriptions and input schemas short and precise.

## Testing

`@effect/vitest` with the tool layer plus `@seelater/mcp-platform/testing`; never a real API.
`mcp-auth` is tested against stubs (`auth/test/oauth-provider.test.ts`,
`cloudflare-workers-stub.ts`); its `./testing` export is also used by the `apps/mcp` smoke test.
