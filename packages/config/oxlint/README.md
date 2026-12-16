# @stash/config-oxlint

Shared oxlint config enforcing [docs/architecture.md](../../../docs/architecture.md). The root
`.oxlintrc.json` extends `oxlintrc.json`; every package keeps `"lint": "oxlint ."`. Override globs
are relative to the repo root.

| Rule | Scope |
|---|---|
| `no-restricted-imports` | Context isolation by package-name prefix (table below) |
| `no-restricted-globals` | `window`, `document`, `localStorage`, `sessionStorage`, `indexedDB`, `navigator`, `fetch`, `chrome`, `browser` banned outside `packages/*/platform/**` |
| `stash/no-relative-packages` | A relative import must resolve inside the importing file's own package |
| `unicorn/filename-case` | kebab-case file names, including `.vue` |
| `import/no-cycle` | No import cycles |
| `vue-sfc/*` | Template rules from `oxlint-plugin-vue-sfc` (`recommended`) |
| `correctness` category | Everything else oxlint rates as wrong |

| Files | May import `@stash/*` |
|---|---|
| `packages/contracts/**` | `contracts-*` only; any other bare specifier except `effect`/`effect/*` is banned. Tests and `vitest.config.ts` may also import `vitest`, `@effect/vitest`, `@stash/config-vitest` |
| `packages/backend/**`, `apps/api/**` | `contracts-*`, `backend-*`, `config-*` |
| `packages/mcp/**`, `apps/mcp/**` | `contracts-*`, `mcp-*`, `config-*` |
| `packages/web/**`, `apps/web/**` | `contracts-*`, `web-*`, `config-*` |
| `packages/extension/**`, `apps/extension/**` | `contracts-*`, `ext-*`, `config-*` |
| `packages/migrate/**`, `apps/migrate/**` | `contracts-*`, `migrate-*`, `config-*` |
| `packages/mac-agent/**`, `apps/mac-agent/**` | `contracts-*`, `mac-agent-*`, `config-*` |

- `stash/no-relative-packages` is the local JS plugin [`plugins/stash-plugin.ts`](plugins/stash-plugin.ts)
  (Node type stripping, so it stays TypeScript). It checks `import`, `export … from` and `import()`
  against the nearest `package.json`. `test/boundaries.test.ts` covers each rule by running the real
  oxlint on a synthetic repo.
- `oxlintrc.json` extends `./node_modules/oxlint-plugin-vue-sfc/configs/recommended.json`, which
  resolves only with pnpm's isolated linker. `nodeLinker: hoisted` would break it.
- oxlint lints only the `<script>` of `.vue` files, so templates are exempt from the globals ban.
  Template diagnostics point at the `<script>` block with `[template line:col]` in the message.

## Typechecking Vue packages

A package with `.vue` files typechecks with `vue-tsc` and pins `typescript` from the `vue` catalog
(TypeScript 6): `vue-tsc` 3.x fails with `ERR_PACKAGE_PATH_NOT_EXPORTED: './lib/tsc'` on TypeScript 7.

```jsonc
// package.json
{
  "scripts": { "typecheck": "vue-tsc --noEmit -p tsconfig.json" },
  "devDependencies": {
    "@stash/config-tsconfig": "workspace:*",
    "typescript": "catalog:vue",
    "vue-tsc": "catalog:"
  }
}
// tsconfig.json
{ "extends": "@stash/config-tsconfig/web.json", "include": ["src", "test"] }
```
