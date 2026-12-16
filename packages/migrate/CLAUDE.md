# CLAUDE.md — packages/migrate

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is the import CLI
[apps/migrate](../../apps/migrate/CLAUDE.md).

| Package | Name | Contents |
|---|---|---|
| `zen/` | `@stash/migrate-zen` | `mozlz4` (Mozilla LZ4 decoder), `zen-session-parser` (tabs of a session store: `recovery.jsonlz4`, `*.baklz4` or JSON) |
| `craft/` | `@stash/migrate-craft` | `craft-export-parser`: links of a Craft Markdown export, deduped by URL |
| `importer/` | `@stash/migrate-importer` | `batch-importer` (dedupe, batching, `POST /links/batch` with retries), `stash-api-client` (typed `HttpApiClient`, from env), `import-command` (the CLI, api client passed as a layer; tested against `test/stash-api-stub.ts`) |

`zen` and `craft` export `./testing` (synthetic fixture paths; in `zen`, an LZ4 encoder) for
`import-command.test.ts` and the `apps/migrate` e2e test.

- May depend on: `@stash/contracts-*` (`HttpApiClient` from `@stash/contracts-api`, schemas from
  `@stash/contracts-domain`), `@stash/migrate-*`, `@stash/config-*`, catalog packages (`effect`;
  `@effect/platform-node` in tests only). Never another context. oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/node.json`, with `@types/node` (`catalog:`).
- No platform package: code uses `FileSystem`, `Path`, `HttpClient` from `effect`; parsers are pure.

## Rules

- Real exports are personal data: never copy them into the repo, tests or logs.
- API URL and token come from env (`STASH_API_URL`, `STASH_API_TOKEN`), never from arguments.
- Imports are idempotent: rely on the API's canonical-URL dedupe.

## Testing

Vitest with `@effect/vitest`. Each parser has a synthetic fixture (invented URLs and titles), built
in the test or a small file under `test/fixtures/`.
