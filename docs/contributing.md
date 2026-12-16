# Contributing

Read [architecture.md](architecture.md), the root [CLAUDE.md](../CLAUDE.md) and the context's own.
Before every commit, in `nix develop`:

```sh
pnpm install
pnpm turbo run lint format:check typecheck test --filter=...[origin/main]
```

## Creating a new package

`packages/<context>/<name>` (never nested), named `@seelater/<prefix>-<name>`, prefix `contracts`,
`backend`, `mcp`, `web`, `ext`, `migrate`, `mac-agent` or `config`.

- `package.json`: `private`, `type: module`, `sideEffects: false`, version `0.0.0`; `exports` one
  entry per public module pointing at source (no wildcards, no barrel); scripts `lint` (`oxlint .`),
  `format:check` (`oxfmt --check .`), `typecheck` (`tsc --noEmit -p tsconfig.json`), `test`
  (`vitest run`); no `build`. Versions `"catalog:"` (add new deps to `pnpm-workspace.yaml` first),
  internal `workspace:*` (only what your context may use). Dev dependencies:
  `@seelater/config-{tsconfig,vitest}`, `@effect/vitest`, `oxfmt`, `oxlint`, `typescript`,
  `vitest`, the types package below.
- `tsconfig.json`: `extends` the base, `include: ["src", "test", "vitest.config.ts"]`.

| Context | `@seelater/config-tsconfig/` | Types package |
|---|---|---|
| contracts | `base.json` | none |
| backend, mcp, `apps/api`, `apps/mcp` | `workers.json` | `@cloudflare/workers-types` |
| web, `apps/web` | `web.json` | none |
| extension, `apps/extension` | `extension.json` | `@types/firefox-webext-browser` |
| migrate, mac-agent and their apps | `node.json` | `@types/node` |

`.vue` files: `vue-tsc` and `"typescript": "catalog:vue"` ([oxlint README](../packages/config/oxlint/README.md)).

- `vitest.config.ts`: `mergeConfig(VitestBase.base, defineProject({ test: { name, include:
  ["test/**/*.test.ts"] } }))` with `import * as VitestBase from "@seelater/config-vitest/vitest-base"`.
  Never set `maxWorkers`.
- Layout: `src/<concept>-<role>.ts`, `test/*.test.ts`; synthetic test data only.
- An app keeps only `smoke/` and `e2e/` tests; `pnpm check:app-tests` fails otherwise
  ([architecture.md](architecture.md#tests-in-apps)).

