# CLAUDE.md — apps/mac-agent

Read the root [CLAUDE.md](../../CLAUDE.md) first.

Node process on a Mac under launchd. It reads iPhone Safari tabs from the iCloud Tabs database
(`CloudTabs.db`, needs Full Disk Access) and posts snapshots to the API with a per-device token.
`src/main.ts` reads env and wires the Node layers to
[packages/mac-agent](../../packages/mac-agent/CLAUDE.md), which holds the logic and its tests.

- May depend on: `@stash/mac-agent-*`, `@stash/contracts-*`, `@stash/config-*`, catalog packages
  (`effect`, `@effect/platform-node`, a SQLite driver). oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/node.json`, with `@types/node` (`catalog:`) in
  devDependencies.
- No platform package: `src/main.ts` provides `NodeFileSystem`, `NodeHttpClient`, `NodeRuntime`.

## Rules

- Open `CloudTabs.db` read-only. Never write to Safari's files.
- API URL, device token and DB path come from env. From a checkout (`install.sh`) the token is a
  `pass://` reference resolved by `pp run`. The standalone installer (`install-standalone.sh`,
  served by the web app with the bundle from `bundle.config.ts`) writes it into the user's launchd
  plist with mode 600. Never commit it.
- The launchd plist in the repo uses placeholders, not real paths or usernames.

## Files

- `src/main.ts`, `bundle.config.ts` (`pnpm bundle` → `dist/stash-mac-agent.mjs`)
- `launchd/com.stash.mac-agent.plist` (template), `install.sh`, `install-standalone.sh`,
  `uninstall.sh`, [README.md](README.md)
- `e2e/launchd-plist.test.ts`: runs `install.sh --print` and `install-standalone.sh`, checks the
  plists. No unit tests here ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)).
