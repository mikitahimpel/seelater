# CLAUDE.md — packages/mac-agent

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: [apps/mac-agent](../../apps/mac-agent/CLAUDE.md),
which wires these packages to Node layers.

| Dir | Name | Contents |
|---|---|---|
| `cloud-tabs/` | `@seelater/mac-agent-cloud-tabs` | `cloud-tabs-reader` (devices and tabs from `CloudTabs.db`, read-only, `node:sqlite`), `cloud-tabs-watcher` (`FileSystem.watch`) |
| `tab-sync/` | `@seelater/mac-agent-tab-sync` | `device-map` (iCloud device to SeeLater device, state file), `post-snapshots`, `sync-loop` (on start, after settled writes, slow poll) |

- Dependencies: `contracts-*` (`HttpApiClient`), `mac-agent-*`, `config-*`, catalog packages
  (`effect`, `@effect/platform-node`). Never another context.
- tsconfig `@seelater/config-tsconfig/node.json` with `@types/node` (`catalog:`).
- No platform package: features take `FileSystem` and `HttpClient` as services, Node and SQLite
  behind small services. Only `apps/mac-agent` provides Node layers.

## Rules

- Open `CloudTabs.db` read-only; never write Safari's files.
- Paths, API URL and device token come from env (`Config`).
- Runs on macOS, stays testable on Linux through its services.

## Testing

`@effect/vitest`. Reader: synthetic SQLite from `cloud-tabs/test/fixtures/make-cloud-tabs-db.ts`,
never a real `CloudTabs.db`. Poster and loop: `tab-sync/test/fixtures/stub-api.ts`. Watcher:
`FileSystem.layerNoop` with `watch`.
