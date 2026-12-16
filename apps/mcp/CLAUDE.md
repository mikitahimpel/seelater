# CLAUDE.md — apps/mcp

Read the root [CLAUDE.md](../../CLAUDE.md) and [packages/mcp/CLAUDE.md](../../packages/mcp/CLAUDE.md)
first.

Cloudflare Worker serving the remote MCP server (a custom connector in Claude). OAuth 2.1 through
`@cloudflare/workers-oauth-provider` (state in KV; sign-in goes through the web app), tools from
`packages/mcp/*`, calls `apps/api` through a Service Binding. Owns no data. The OAuth code is
`@stash/mcp-auth`; this Worker only wires it.

- May depend on: `@stash/contracts-*`, `@stash/mcp-*`, `@stash/config-*`, catalog packages.
  oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/workers.json`.
- Platform: `@stash/mcp-platform`. The entry builds the api client from the `API` Service Binding;
  only the entry touches `env`.

## Auth flow

- The client has no token of its own: each sign-in mints an api token for its grant and stores it
  in the grant props.
- `/authorize/session` works only where the MCP server shares the web origin (`MCP_ORIGIN` is
  `WEB_ORIGIN`). It reads the `stash_session` cookie, sends a browser without one to
  `/login?redirect=/authorize/session?state=…`, mints the token for the session's user
  (`ApiClient.createMcpTokenForSession`, internal endpoint) before taking the upstream
  transaction, and revokes it (`ApiClient.revokeOwnToken`) if that fails.
- On any other origin `/authorize*` answers 503; existing grants keep working.
- Every `/mcp` request checks the token (`ApiClient.isTokenActive`; revoked → revoke the grant,
  401 `invalid_token`), then provides it as `ApiClient.GrantApiToken`.

## Rules

- Keep the entry small: OAuth provider, MCP transport, tool registration.
- Origins and the KV namespace come from env. No allowlist, no secret. Never log the cookie or the
  token.
- `MCP_ORIGIN` is the OAuth issuer and, with `/mcp`, the resource. With a custom domain it is the
  site's host and requests arrive from the web Worker over a Service Binding with the public URL.
  The Worker also answers on its old `workers.dev` origin (`MCP_LEGACY_ORIGINS`) with a provider
  of that origin (`OAuthProvider.make`). Never derive an origin from the request alone.

## Files and tests

- `src/worker.ts` (entry), `src/worker-env.ts` (bindings, kept in sync with `alchemy.run.ts`),
  `src/mcp-server.ts` (transport from `effect/ai/McpServer`, tool registration)
- `smoke/worker.test.ts` with `smoke/cloudflare-workers-stub.ts`: imports `src/worker.ts`, uses
  `@stash/mcp-auth/testing` and `@stash/mcp-platform/testing`, checks `/mcp` with every tool, a
  revoked token answered 401, and 503 on other origins. No unit tests here
  ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)).
