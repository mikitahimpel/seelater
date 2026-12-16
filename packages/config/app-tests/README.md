# @seelater/config-app-tests

`pnpm check:app-tests` fails when a test in `apps/` is not a smoke or e2e check of the whole app
([rule](../../../docs/architecture.md#tests-in-apps)). Turbo runs it as `//#check:app-tests`; every
`test` depends on it. No `exports`; the root script runs `src/main.ts` with Node.

| File | What |
|---|---|
| `src/app-tests.ts` | the rule: where tests live, what they may import, what smoke and e2e must do, apps' Vitest `include`, Swift UI tests |
| `src/app-entries.ts` | each app's entries, the only app code a test may import; a new app adds its entries with its first smoke test |
| `src/main.ts` | lists `apps/` with `git ls-files`, runs the rule, prints one line per problem |

Imports are read with regexes (static `import` / `export … from`, `import "x"`, `import("x")`;
`import type` ignored). `test/app-tests.test.ts` runs the rule on synthetic trees.
