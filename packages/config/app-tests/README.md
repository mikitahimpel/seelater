# @stash/config-app-tests

`pnpm check:app-tests`: fails when a test in `apps/` is not a smoke or e2e check of the whole app
([rule](../../../docs/architecture.md#tests-in-apps)). Turbo runs it as `//#check:app-tests`, which
every package's `test` depends on.

| File | What it does |
|---|---|
| `src/app-tests.ts` | The rule over a list of files: where tests live, what they may import, what smoke and e2e tests must do, the apps' Vitest `include`, Swift UI tests |
| `src/app-entries.ts` | Each app's entries, the only app code a test may import. A new app adds its entries with its first smoke test |
| `src/main.ts` | Lists `apps/` with `git ls-files`, runs the rule, prints one line per problem |

Imports are read with regular expressions: static `import` / `export … from`, `import "x"`,
`import("x")` with a string literal; `import type` is ignored. `test/app-tests.test.ts` runs the
rule on synthetic trees. No `exports`; the root script runs `src/main.ts` with Node.
