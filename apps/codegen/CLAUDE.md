# CLAUDE.md — apps/codegen

Root [CLAUDE.md](../../CLAUDE.md) first.

CLI that writes the Swift API client (from `@seelater/contracts-swift-gen`) and conformance fixtures
(from `@seelater/contracts-api/conformance-fixtures`) into `packages/ios/api`, emptying both
generated folders first. Wiring only.

- Dependencies: `contracts-*`, `config-*`, catalog packages (`effect`, `@effect/platform-node`).
- tsconfig `@seelater/config-tsconfig/node.json` with `@types/node`.

```sh
pnpm codegen                                                     # into packages/ios/api
pnpm --filter @seelater/codegen run generate --out <swift-package>  # elsewhere
```

Run before every Swift build and test; output is never committed. One e2e test
(`e2e/generate.test.ts`: `src/main.ts` in its own Node process, temp folder); generator tests
belong in `packages/contracts/swift-gen`.
