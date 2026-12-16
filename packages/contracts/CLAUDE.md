# CLAUDE.md — packages/contracts

Root [CLAUDE.md](../../CLAUDE.md) first. The only code shared across contexts: domain model and
HTTP API. No I/O.

| Dir | Name | Contents |
|---|---|---|
| `domain/` | `@seelater/contracts-domain` | Effect Schemas (link, `./link-event`, tag, device, tab, command, token, digest, `./user`, invite, `./sign-in`, tagged errors) |
| `api/` | `@seelater/contracts-api` | `SeeLaterApi` HttpApi, `InternalApi` (`./internal-api`), `./openapi.json` (committed spec plus `LinkEvent`), `./conformance-fixtures` (wire values the Swift tests decode) |
| `swift-gen/` | `@seelater/contracts-swift-gen` | `./generate`: Swift models, clients, conformance table from `openapi.json`; pure, `apps/codegen` writes them. Snapshots in `test/snapshots/fixture/`: after a change run `pnpm --filter @seelater/contracts-swift-gen test -u` and read the diff |

- Dependencies: `effect` (`effect/http-api`, `effect/http` in `api/`), other `contracts-*` (`api`
  on `domain`, never reverse), `config-*` and `vitest` / `@effect/vitest` as dev. oxlint rejects
  any other bare import (`@effect/*`, Node built-ins).
- tsconfig `@seelater/config-tsconfig/base.json` (no DOM, Workers or Node types).

## Rules

- Contracts change first. Prefer additive changes; a rename or removal updates consumers in the
  same PR.
- Errors are tagged schemas in `domain`, attached to endpoints in `api`. Validation lives in
  schemas.
- Every exported schema has an `identifier` equal to its name. On a transformation (`decodeTo`,
  `Trim`, tagged error) use `Schema.annotateEncoded({ identifier })` (plain `annotate` yields
  `<Id>Encoded`). A schema used only in a query or path gets none (`PageSize`).
- Every time field is `Timestamp.Timestamp` (`domain/src/timestamp.ts`), never
  `Schema.DateTimeUtcFromString`.
- After a schema or endpoint change run `pnpm --filter @seelater/contracts-api openapi` and commit
  `api/openapi.json` (`api/test/openapi.test.ts` fails while stale). A shape Swift cannot map fails
  swift-gen's tests (`UnsupportedSchema`).

## HTTP mapping (`api/`)

- Domain errors carry no status; `api/src/error-statuses.ts` annotates them (`ValidationError`
  400, `Unauthorized` 401, `Forbidden` 403, `NotFound` 404, `Conflict` 409, `RateLimited` 429,
  `LoginNotAllowed` 403, `UpgradeRequired` 426).
- Every endpoint is guarded by `Authorization` from `./security` (bearer API token, then session
  cookie) except `pairings.claim`, `invites.check` and the open half of `signIn` (`providers`,
  passkey ceremonies, Google start and callback, `googleExchange`); the rest of `signIn` answers
  `Forbidden` to an API token. It provides `CurrentPrincipal` and `CurrentUser`. Owner-only
  endpoints declare `Forbidden`.
- `InternalApi` has no auth middleware: `apps/api` serves it on a named entrypoint reachable by
  Service Binding. One endpoint, `internal.createMcpTokenForSession`
  (`POST /internal/mcp-tokens/session`), called by `apps/mcp`.

## Testing

`@effect/vitest`: valid input round-trips, invalid fails with the expected issue; test the API
shape (groups, paths, schemas), not behavior.
