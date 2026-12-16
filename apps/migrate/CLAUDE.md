# CLAUDE.md — apps/migrate

Root [CLAUDE.md](../../CLAUDE.md) first.

One-off CLI importing links from Zen session backups or a Craft export. Wiring only; logic in
[packages/migrate](../../packages/migrate/CLAUDE.md).

- Dependencies: `contracts-*`, `migrate-*`, `config-*`, catalog packages (`effect`,
  `@effect/platform-node`).
- tsconfig `@seelater/config-tsconfig/node.json` with `@types/node` (`catalog:`).
- No platform package: `src/main.ts` provides `@effect/platform-node`.

## Rules

- Real exports are personal data: read from the gitignored `data/` or a command-line path; never
  copy into the repo, tests or logs.
- API URL and token come from env (`pass://` reference, `pp run`).
- Imports are idempotent (API's canonical-URL dedupe); support `--dry-run`.

## Running

```sh
pnpm --filter @seelater/migrate run import --zen <file> --dry-run   # counts only: no env, no network
pnpm --filter @seelater/migrate run import --craft <dir> --dry-run
PROTON_PASS_AGENT_REASON="seelater import" pp run --env-file .env -- \
  pnpm --filter @seelater/migrate run import --zen <file> [--batch-size <n>]
```

- Use `run import`: bare `pnpm import` is a pnpm built-in. Paths are relative to `INIT_CWD`.
  `--zen` takes `recovery.jsonlz4`, `*.baklz4` or JSON.
- Batches post one at a time; rate limits, transport errors and 5xx retry with exponential
  `Schedule`. Resume a failed import by running it again.

## Files and tests

`src/main.ts`; `e2e/import-cli.test.ts` runs the CLI with `--dry-run` on the `./testing` fixtures
of `migrate-zen` and `migrate-craft`. The command against a stub API is tested in
`@seelater/migrate-importer`.
