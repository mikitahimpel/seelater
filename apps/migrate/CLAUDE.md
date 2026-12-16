# CLAUDE.md — apps/migrate

Read the root [CLAUDE.md](../../CLAUDE.md) first.

One-off CLI importing links from Zen session backups (`recovery.jsonlz4`) or a Craft export.
Wiring only; parsers and the importer live in [packages/migrate](../../packages/migrate/CLAUDE.md).

- May depend on: `@stash/contracts-*`, `@stash/migrate-*`, `@stash/config-*`, catalog packages
  (`effect`, `@effect/platform-node`). oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/node.json`, with `@types/node` (`catalog:`).
- No platform package: `src/main.ts` provides `@effect/platform-node`.

## Rules

- Real exports are personal data. Read them from the gitignored `data/` folder or a path on the
  command line. Never copy them into the repo, tests or logs.
- API URL and token come from env (`pass://` reference, `pp run`).
- Imports are idempotent: rely on the API's canonical-URL dedupe and support `--dry-run`.

## Running

```sh
pnpm --filter @stash/migrate run import --zen <file> --dry-run   # counts only: no env, no network
pnpm --filter @stash/migrate run import --craft <dir> --dry-run
PROTON_PASS_AGENT_REASON="stash import" pp run --env-file .env -- \
  pnpm --filter @stash/migrate run import --zen <file> [--batch-size <n>]
```

- Use `run import`: bare `pnpm import` is a pnpm built-in.
- Paths are relative to where pnpm runs (`INIT_CWD`). `--zen` takes `recovery.jsonlz4`,
  `*.baklz4` or plain JSON.
- Batches post one at a time; rate limits, transport errors and 5xx retry with an exponential
  `Schedule`. Resume a failed import by running it again.

## Files and tests

- `src/main.ts`
- `e2e/import-cli.test.ts`: runs the CLI with `--dry-run` on the fixtures from
  `@stash/migrate-zen/testing` and `@stash/migrate-craft/testing`
  ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)). The command against a stub
  API is tested in `@stash/migrate-importer`.
