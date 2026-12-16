# CLAUDE.md — packages/mac-agent

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is
[apps/mac-agent](../../apps/mac-agent/CLAUDE.md), which wires these packages to Node layers.

| Package | Name | Contents |
|---|---|---|
| `cloud-tabs/` | `@stash/mac-agent-cloud-tabs` | `cloud-tabs-reader`: devices and tabs from `CloudTabs.db` (read-only, `node:sqlite`); `cloud-tabs-watcher`: stream of database changes (`FileSystem.watch` on its directory) |
| `tab-sync/` | `@stash/mac-agent-tab-sync` | `device-map`: iCloud device → Stash device, in a state file; `post-snapshots`: registers devices and posts changed snapshots; `sync-loop`: a run on start, after each settled write and on a slow poll |

- May depend on: `@stash/contracts-*` (API through `HttpApiClient` from `@stash/contracts-api`,
  schemas from `@stash/contracts-domain`), `@stash/mac-agent-*`, `@stash/config-*`, catalog packages
  (`effect`, `@effect/platform-node`). Never another context. oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/node.json`, with `@types/node` (`catalog:`).
- No platform package: features take `FileSystem` and `HttpClient` as services and keep Node and
  SQLite access behind small services (`cloud-tabs-reader`). Only `apps/mac-agent` provides the
  Node layers.

## Rules

- Open `CloudTabs.db` read-only. Never write to Safari's files.
- Paths, API URL and device token come from env (`Config`).
- The code runs on macOS but stays testable on Linux through its services.

## Testing

Vitest with `@effect/vitest`. Reader: synthetic SQLite from
`cloud-tabs/test/fixtures/make-cloud-tabs-db.ts`, never a real `CloudTabs.db`. Poster and loop:
`tab-sync/test/fixtures/stub-api.ts`. Watcher: `FileSystem.layerNoop` with `watch`.
