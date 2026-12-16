# Contributing

Read [architecture.md](architecture.md) and the root [CLAUDE.md](../CLAUDE.md) first. Each context
has its own `CLAUDE.md` in `packages/<context>/` and `apps/<x>/`.

Before every commit, inside `nix develop`:

```sh
pnpm install
pnpm turbo run lint format:check typecheck test --filter=...[origin/main]
```

## Creating a new package

`packages/<context>/<name>` (glob `packages/*/*`, never nested in another package). Name
`@stash/<prefix>-<name>`, prefix one of `contracts`, `backend`, `mcp`, `web`, `ext` (extension),
`migrate`, `mac-agent`, `config`. Folders and files are kebab-case.

### 1. `package.json`

```jsonc
// packages/backend/links/package.json
{
  "name": "@stash/backend-links",
  "version": "0.0.0",
  "private": true,
  "type": "module",
  "sideEffects": false,
  "exports": {
    "./save-link": "./src/save-link.ts",
    "./links-repo": "./src/links-repo.ts"
  },
  "scripts": {
    "lint": "oxlint .",
    "format:check": "oxfmt --check .",
    "typecheck": "tsc --noEmit -p tsconfig.json",
    "test": "vitest run"
  },
  "dependencies": {
    "@stash/contracts-domain": "workspace:*",
    "effect": "catalog:"
  },
  "devDependencies": {
    "@cloudflare/workers-types": "catalog:",
    "@effect/vitest": "catalog:",
    "@stash/config-tsconfig": "workspace:*",
    "@stash/config-vitest": "workspace:*",
    "oxfmt": "catalog:",
    "oxlint": "catalog:",
    "typescript": "catalog:",
    "vitest": "catalog:"
  }
}
```

- `exports`: one entry per public module, pointing at source; no wildcards, no barrel.
- Depend only on packages your context may use (table in `CLAUDE.md`); oxlint enforces it.
- Third-party versions are `"catalog:"`; add a new dependency to `pnpm-workspace.yaml` first.
- No `build` script (just-in-time packages).

### 2. `tsconfig.json`

| Context | Base | Types package |
|---|---|---|
| contracts | `@stash/config-tsconfig/base.json` | none |
| backend, mcp, `apps/api`, `apps/mcp` | `@stash/config-tsconfig/workers.json` | `@cloudflare/workers-types` |
| web, `apps/web` | `@stash/config-tsconfig/web.json` | none |
| extension, `apps/extension` | `@stash/config-tsconfig/extension.json` | `@types/firefox-webext-browser` |
| migrate, mac-agent, `apps/mac-agent`, `apps/migrate` | `@stash/config-tsconfig/node.json` | `@types/node` |

```jsonc
// packages/backend/links/tsconfig.json
{
  "extends": "@stash/config-tsconfig/workers.json",
  "include": ["src", "test", "vitest.config.ts"]
}
```

A package with `.vue` files typechecks with `vue-tsc --noEmit -p tsconfig.json` and
`"typescript": "catalog:vue"` ([packages/config/oxlint/README.md](../packages/config/oxlint/README.md)).

### 3. `vitest.config.ts`

The root `vitest.config.ts` picks up every `packages/*/*/vitest.config.ts`. Merge the base from
`@stash/config-vitest`, which caps workers (root `CLAUDE.md` → Resource limits); never set
`maxWorkers`.

```ts
// packages/backend/links/vitest.config.ts
import * as VitestBase from "@stash/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    test: {
      name: "backend-links",
      include: ["test/**/*.test.ts"],
    },
  }),
);
```

### 4. Source and tests

```
packages/backend/links/
  package.json  tsconfig.json  vitest.config.ts
  src/    save-link.ts  links-repo.ts
  test/   save-link.test.ts
```

- Files are `<concept>-<role>`; flat until more than about 5-7 files, then a folder per use case.
- Tests use synthetic data only.
- Unit tests live in packages. An app keeps only `smoke/` and `e2e/` tests and its
  `vitest.config.ts` includes only those; `pnpm check:app-tests` fails otherwise
  ([architecture.md](architecture.md#tests-in-apps)).

Then run `pnpm install` to link the package, and the checks above.
