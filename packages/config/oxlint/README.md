# @seelater/config-oxlint

Shared oxlint config enforcing [docs/architecture.md](../../../docs/architecture.md). The root
`.oxlintrc.json` extends `oxlintrc.json`; every package keeps `"lint": "oxlint ."`. Override globs
are relative to the repo root.

| Rule | Scope |
|---|---|
| `no-restricted-imports` | context isolation by package-name prefix (table below) |
| `no-restricted-globals` | `window`, `document`, `localStorage`, `sessionStorage`, `indexedDB`, `navigator`, `fetch`, `chrome`, `browser` outside `packages/*/platform/**` |
| `seelater/no-relative-packages` | a relative import must resolve inside the importing file's package |
| `unicorn/filename-case` | kebab-case, `.vue` included |
| `import/no-cycle` | no cycles |
| `vue-sfc/*` | `oxlint-plugin-vue-sfc` `recommended` |
| `correctness` | everything else oxlint rates as wrong |

| Files | May import `@seelater/*` |
|---|---|
| `packages/contracts/**` | `contracts-*` only; any other bare specifier except `effect`/`effect/*` is banned (tests and `vitest.config.ts` may also import `vitest`, `@effect/vitest`, `@seelater/config-vitest`) |
| `packages/backend/**`, `apps/api/**` | `contracts-*`, `backend-*`, `config-*` |
| `packages/mcp/**`, `apps/mcp/**` | `contracts-*`, `mcp-*`, `config-*` |
| `packages/web/**`, `apps/web/**` | `contracts-*`, `web-*`, `config-*` |
| `packages/extension/**`, `apps/extension/**` | `contracts-*`, `ext-*`, `config-*` |
| `packages/migrate/**`, `apps/migrate/**` | `contracts-*`, `migrate-*`, `config-*` |
| `packages/mac-agent/**`, `apps/mac-agent/**` | `contracts-*`, `mac-agent-*`, `config-*` |

- `seelater/no-relative-packages` is the local plugin [`plugins/seelater-plugin.ts`](plugins/seelater-plugin.ts)
  (Node type stripping, so TypeScript). `test/boundaries.test.ts` runs the real oxlint on a
  synthetic repo for each rule.
- `oxlintrc.json` extends `./node_modules/oxlint-plugin-vue-sfc/configs/recommended.json`, which
  resolves only with pnpm's isolated linker; `nodeLinker: hoisted` breaks it.
- oxlint lints only a `.vue` file's `<script>`, so templates are exempt from the globals ban;
  template diagnostics carry `[template line:col]`.

## Typechecking Vue packages

A package with `.vue` files uses `vue-tsc` and `typescript` from the `vue` catalog (TypeScript 6):
`vue-tsc` 3.x fails on TypeScript 7 (`ERR_PACKAGE_PATH_NOT_EXPORTED: './lib/tsc'`).

```jsonc
// package.json
{
  "scripts": { "typecheck": "vue-tsc --noEmit -p tsconfig.json" },
  "devDependencies": {
    "@seelater/config-tsconfig": "workspace:*",
    "typescript": "catalog:vue",
    "vue-tsc": "catalog:"
  }
}
// tsconfig.json
{ "extends": "@seelater/config-tsconfig/web.json", "include": ["src", "test"] }
```
