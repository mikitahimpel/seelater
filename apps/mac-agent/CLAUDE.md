# CLAUDE.md — apps/mac-agent

Root [CLAUDE.md](../../CLAUDE.md) first.

Node process under launchd: reads iPhone Safari tabs from `CloudTabs.db` (needs Full Disk Access)
and posts snapshots with a per-device token. `src/main.ts` reads env and wires Node layers
(`NodeFileSystem`, `NodeHttpClient`, `NodeRuntime`) to
[packages/mac-agent](../../packages/mac-agent/CLAUDE.md).

- Dependencies: `mac-agent-*`, `contracts-*`, `config-*`, catalog packages (`effect`,
  `@effect/platform-node`, a SQLite driver).
- tsconfig `@seelater/config-tsconfig/node.json` with `@types/node` (`catalog:`).

## Rules

- Open `CloudTabs.db` read-only; never write Safari's files.
- API URL, device token and DB path come from env. From a checkout (`install.sh`) the token is a
  `pass://` reference resolved by `pp run`; the standalone installer (`install-standalone.sh`,
  served by the web app with the `bundle.config.ts` bundle) writes it into the launchd plist with
  mode 600. Never commit it.
- The repo's launchd plist uses placeholders, not real paths or usernames.

## Files

- `src/main.ts`, `bundle.config.ts` (`pnpm bundle` → `dist/stash-mac-agent.mjs`),
  `launchd/com.stash.mac-agent.plist` (template), `install.sh`, `install-standalone.sh`,
  `uninstall.sh`, [README.md](README.md)
- `e2e/launchd-plist.test.ts`: runs `install.sh --print` and `install-standalone.sh`, checks the
  plists. No unit tests here.
