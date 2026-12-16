# CLAUDE.md — apps/codegen

Read the root [CLAUDE.md](../../CLAUDE.md) first.

CLI that writes the Swift API client into `packages/ios/api`: the Swift from
`@stash/contracts-swift-gen` and the conformance fixtures from
`@stash/contracts-api/conformance-fixtures`. It empties both generated folders first. Wiring only;
the generator lives in `packages/contracts/swift-gen`.

- May depend on: `@stash/contracts-*`, `@stash/config-*`, catalog packages (`effect`,
  `@effect/platform-node`). oxlint enforces it.
- tsconfig base: `@stash/config-tsconfig/node.json`, with `@types/node` in devDependencies.

```sh
pnpm codegen                                                    # into packages/ios/api
pnpm --filter @stash/codegen run generate --out <swift-package>  # anywhere else
```

Run it before every Swift build and test. Its output is never committed.

Tests: one e2e run (`e2e/generate.test.ts`, `src/main.ts` in its own Node process into a temp
folder). Generator tests belong in `packages/contracts/swift-gen`.
