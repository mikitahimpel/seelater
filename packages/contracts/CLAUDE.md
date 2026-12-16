# CLAUDE.md — packages/contracts

Read the root [CLAUDE.md](../../CLAUDE.md) first.

The only code shared across contexts: the domain model and the HTTP API. Every context depends on
contracts; contracts depend on no context.

| Package | Name | Contents |
|---|---|---|
| `domain/` | `@stash/contracts-domain` | Effect Schemas: timestamp, link, stream events (`./link-event`), tag, device, tab, command, token, digest, user and account (`./user`), invite, sign-in methods (`./sign-in`), tagged errors |
| `api/` | `@stash/contracts-api` | `HttpApi` definition (groups links, search, tabs, devices, tokens, auth, digest, pairings, connect, members, invites, events, signIn) and `InternalApi` (`./internal-api`) for Worker-to-Worker calls. `./openapi.json` is the committed spec of `StashApi` plus `LinkEvent` (`src/link-event-component.ts`). `./conformance-fixtures`: synthetic wire values the Swift tests decode |
| `swift-gen/` | `@stash/contracts-swift-gen` | `./generate`: Swift models, group clients and conformance table for `packages/ios/api`, from `openapi.json` only. Pure: returns files, `apps/codegen` writes them. Snapshot tests in `test/snapshots/fixture/`: after a generator change run `pnpm --filter @stash/contracts-swift-gen test -u` and read the diff |

- May depend on: `effect` (including `effect/http-api` and `effect/http` for `api/`), other
  `@stash/contracts-*` (`api` on `domain`, never the reverse), `@stash/config-*` as devDependencies,
  `vitest` and `@effect/vitest` in tests. oxlint rejects any other bare import, including
  `@effect/*` and Node built-ins.
- tsconfig base: `@stash/config-tsconfig/base.json` (no DOM, Workers or Node types).
- No platform: pure schemas, types and API description, no I/O.

## Rules

- Contracts change first; each context then implements its side.
- Changes break every consumer. Prefer additive ones; for a rename or removal update consumers in
  the same PR.
- Errors are tagged error schemas in `domain`, attached to endpoints in `api`.
- Validation lives in schemas (brands, filters).
- Every exported schema gets an `identifier` equal to its name. On a transformation (`decodeTo`,
  `Trim`, a tagged error) use `Schema.annotateEncoded({ identifier })`: a plain `annotate` yields
  `<Id>Encoded`. A schema used only in a query or path gets none when the HTTP layer re-encodes it
  (`PageSize`).
- Every time field is `Timestamp.Timestamp` (`domain/src/timestamp.ts`), never
  `Schema.DateTimeUtcFromString`.
- After changing a schema or endpoint run `pnpm --filter @stash/contracts-api openapi` and commit
  `api/openapi.json` (`api/test/openapi.test.ts` fails while stale). A shape the Swift generator
  cannot map fails swift-gen's tests (`UnsupportedSchema`).

## HTTP mapping (`api/`)

- Domain errors carry no status. `api/src/error-statuses.ts` annotates them (`ValidationError` 400,
  `Unauthorized` 401, `Forbidden` 403, `NotFound` 404, `Conflict` 409, `RateLimited` 429,
  `LoginNotAllowed` 403, `UpgradeRequired` 426); groups attach the annotated schemas.
- Every endpoint is guarded by `Authorization` from `./security` (bearer API token, then session
  cookie), except `pairings.claim`, `invites.check` and the open half of `signIn` (`providers`,
  passkey ceremonies, Google start and callback, `googleExchange`). The rest of `signIn` also
  answers `Forbidden` to an API token. `Authorization` provides `CurrentPrincipal` and
  `CurrentUser` (id and role). Owner-only endpoints declare `Forbidden`.
- `InternalApi` is a separate `HttpApi` with no auth middleware: `apps/api` serves it only on a
  named entrypoint reachable by Service Binding. One endpoint,
  `internal.createMcpTokenForSession` (`POST /internal/mcp-tokens/session`), called by `apps/mcp`.

## Testing

Vitest with `@effect/vitest`. Decode and encode synthetic values: valid input round-trips, invalid
input fails with the expected issue. Test the API definition's shape (groups, paths, schemas), not
behavior.

## Files

- `domain/src/link.ts`, `domain/src/link-errors.ts`, `api/src/links-group.ts`,
  `api/src/stash-api.ts`, `domain/test/link.test.ts`
- Exports: `"./link": "./src/link.ts"`, used as `import * as Link from "@stash/contracts-domain/link"`.
