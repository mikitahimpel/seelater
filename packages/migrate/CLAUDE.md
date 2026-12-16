# CLAUDE.md — packages/migrate

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: [apps/migrate](../../apps/migrate/CLAUDE.md).

| Dir | Name | Contents |
|---|---|---|
| `zen/` | `@seelater/migrate-zen` | `mozlz4` decoder, `zen-session-parser` (`recovery.jsonlz4`, `*.baklz4` or JSON) |
| `craft/` | `@seelater/migrate-craft` | `craft-export-parser`: links of a Markdown export, deduped by URL |
| `importer/` | `@seelater/migrate-importer` | `batch-importer` (dedupe, `POST /links/batch` with retries), `seelater-api-client` (from env), `import-command` (tested against `test/seelater-api-stub.ts`) |

`zen` and `craft` export `./testing` (synthetic fixture paths; an LZ4 encoder in `zen`).

- Dependencies: `contracts-*` (`HttpApiClient`), `migrate-*`, `config-*`, catalog packages
  (`@effect/platform-node` in tests only). Never another context.
- tsconfig `@seelater/config-tsconfig/node.json` with `@types/node` (`catalog:`).
- No platform package: `FileSystem`, `Path`, `HttpClient` from `effect`; parsers are pure.

## Rules

- Real exports are personal data: never in the repo, tests or logs.
- API URL and token come from env (`STASH_API_URL`, `STASH_API_TOKEN`), never arguments.
- Imports are idempotent: rely on the API's canonical-URL dedupe.
- Each parser has a synthetic fixture (invented URLs and titles); tests use `@effect/vitest`.
