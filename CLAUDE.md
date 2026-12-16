# CLAUDE.md — stash (repo root)

Stash collects links and open tabs from every device into one searchable, AI-organized store.
Design: [docs/architecture.md](docs/architecture.md). This file holds the rules every context
shares; each context adds its own in its `CLAUDE.md`. Never read another context's code or
`CLAUDE.md`.

## Repo map

```
apps/                 bin: entry points only (wiring, configs, manifests, migrations); tests only in smoke/ and e2e/
  api/                Cloudflare Worker: Effect HttpApi server, queue consumer, cron    → apps/api/CLAUDE.md
  mcp/                Cloudflare Worker: remote MCP server, calls api via Service Binding → apps/mcp/CLAUDE.md
  web/                Vue 3 SPA on Workers Static Assets                                → apps/web/CLAUDE.md
  extension/          WXT extension for Zen / Firefox                                   → apps/extension/CLAUDE.md
  mac-agent/          Node process under launchd, reads Safari iCloud Tabs              → apps/mac-agent/CLAUDE.md
  migrate/            one-off import CLI (Zen sessions, Craft export)                   → apps/migrate/CLAUDE.md
  codegen/            writes the Swift API client into packages/ios/api (`pnpm codegen`) → apps/codegen/CLAUDE.md
  ios/                iPhone app: XcodeGen project, app, share extension, App Intent (Swift) → apps/ios/README.md
  landing/            the public landing page at seelater.link: static Vite build, no JS → apps/landing/CLAUDE.md
packages/             lib: all the code, each package with its unit tests
  contracts/          the ONLY code shared across contexts (domain schemas, HttpApi, openapi.json, swift-gen) → packages/contracts/CLAUDE.md
  backend/            api features (links, enrichment, search, tabs, auth, users, digest), server → packages/backend/CLAUDE.md
  mcp/                MCP tools                                                         → packages/mcp/CLAUDE.md
  web/                web features and UI kit                                           → packages/web/CLAUDE.md
  extension/          extension features                                                → packages/extension/CLAUDE.md
  migrate/            import parsers (Zen, Craft) and the batch importer                → packages/migrate/CLAUDE.md
  mac-agent/          mac-agent features: cloud-tabs (Safari's database), tab-sync      → packages/mac-agent/CLAUDE.md
  ios/                Swift packages, outside pnpm: api/ (generated client), platform/, auth/, capture/, links/, open-tabs/, digest/, ui/ → packages/ios/CLAUDE.md
  config/             tsconfig/ (per-context bases), oxlint/ (shared config + boundary rules), vitest/ (shared base), app-tests/ (the apps/ test rule)
release/              the release commands' scripts (`nix run .#release-ios`, `nix run .#deploy`, see flake.nix)
docs/                 architecture.md, contributing.md (how to add a package), deploy.md, native.md (plan)
```

**Apps are bin, packages are lib.** An app holds what a runtime, build tool or the deploy reads
(Worker or `main.ts`, Vite / WXT configs, manifests, icons, migrations, install scripts) and wires
layers; all other code is in packages. A file in an app that needs a unit test moves to a package.
An app keeps only smoke tests (`apps/<app>/smoke/`) and end-to-end tests (`apps/<app>/e2e/`; in
`apps/ios`, only XCUITests in `e2e/`). `pnpm check:app-tests` enforces this before every `test`
([docs/architecture.md](docs/architecture.md#tests-in-apps)).

Workspace globs are `apps/*` and `packages/*/*`. A package is `packages/<context>/<name>`, never
nested inside another package.

## Commands

```sh
nix develop                                                             # dev shell from flake.nix: Node, pnpm, xcodegen, gh, jq
pnpm install                                                            # inside it (pnpm's version is packageManager)
pnpm turbo run lint format:check typecheck test --filter=...[origin/main]  # check what changed (before every commit)
pnpm turbo run lint format:check typecheck test                         # check everything (what CI runs)
pnpm --filter @stash/<package> test                                     # one package
pnpm format                                                             # oxfmt --write the whole repo
pnpm dev:api                                                            # api Worker + D1 + Queue + web Static Assets locally via Alchemy (no credentials), see docs/alchemy.md
pnpm dev:web                                                            # web SPA with hot reload (Vite on 0.0.0.0:5173)
pnpm codegen                                                            # Swift client + fixtures into packages/ios/api (before any Swift build)
pnpm check:app-tests                                                    # tests in apps/ are smoke or e2e only (turbo runs it before `test`)
nix run .#deploy                                                        # real deploy of stage prod from origin/main (--plan to preview), see docs/deploy.md
nix run .#release-ios                                                   # TestFlight build from origin/main (--no-upload for a local .ipa), see apps/ios/README.md
```

- Lint is `oxlint`, format is `oxfmt` (`printWidth` 100; Markdown is not formatted), typecheck is
  `tsc` (TypeScript 7), or `vue-tsc` (TypeScript 6 from `catalog:vue`) in packages with `.vue`
  files. Tests use Vitest.
- **Every tool is defined once, in `flake.nix`** (`nix develop`; CI runs each step in it): Node,
  `xcodegen`, `gh`, `jq`. pnpm's version is `packageManager`, run through Corepack. Xcode can't come
  from Nix: `xcodeVersion` in the flake names it and the shell warns on another. Add a new tool to
  the flake, never to a README as an install step; npm tools stay dependencies in the catalog.
- The Cloudflare CLI is `cf` (`pnpm exec cf`, pinned in the catalog) for one-off commands on
  resources (D1, DNS). Deploys and local dev stay with Alchemy. No Wrangler or Wrangler config;
  translate Wrangler commands from Cloudflare's docs with `cf cli search`.
- Every package defines the same four scripts: `lint`, `format:check`, `typecheck`, `test`.
- Versions come from the pnpm catalog (`pnpm-workspace.yaml`): `"catalog:"` in `package.json`,
  never a literal; add new third-party deps to the catalog first.

## Resource limits

The dev machine is shared, so the repo caps its own parallelism (agents and CI inherit it):

- **Turbo: 4 tasks at once**, `"concurrency": "4"` in `turbo.json`, for root scripts and direct
  `pnpm turbo run …` alike (`packages/config/tsconfig/test/turbo-concurrency.test.ts`).
- **Vitest: 2 workers per run**, `maxWorkers: 2` in `@stash/config-vitest`, merged by every
  package's `vitest.config.ts` (`packages/config/vitest/test/max-workers.test.ts`). The root
  `vitest.config.ts` sets the same cap.

Agents must not raise these caps (no higher `--concurrency`, `maxWorkers` or `VITEST_MAX_WORKERS`,
no package config that sets `maxWorkers`), and must not start full-repo runs in parallel (two
`pnpm turbo run …` at once). Prefer `--filter=...[origin/main]` to a full run.

## Context isolation

| Package lives in | May depend on |
|---|---|
| `packages/contracts/*` | `effect` only |
| `packages/backend/*`, `apps/api` | `contracts/*`, `backend/*` |
| `packages/mcp/*`, `apps/mcp` | `contracts/*`, `mcp/*` |
| `packages/web/*`, `apps/web` | `contracts/*`, `web/*` |
| `packages/extension/*`, `apps/extension` | `contracts/*`, `extension/*` |
| `packages/migrate/*`, `apps/migrate` | `contracts/*`, `migrate/*` |
| `packages/mac-agent/*`, `apps/mac-agent` | `contracts/*`, `mac-agent/*` |
| `apps/codegen` | `contracts/*` |
| `apps/landing` | none (no `@stash/*` package but `config/*`) |
| `packages/ios/*` (Swift) | each other; no pnpm package, reads only the generated sources |
| `apps/ios` (Swift) | `packages/ios/*` |
| `packages/config/*` | none (consumed by all, as dev tooling) |

- Package names carry the context prefix: `@stash/contracts-*`, `@stash/backend-*`, `@stash/mcp-*`,
  `@stash/web-*`, `@stash/ext-*` (extension), `@stash/migrate-*`, `@stash/mac-agent-*`,
  `@stash/config-*`. oxlint's `no-restricted-imports` rejects other contexts' prefixes per directory.
- A package imports only what its `package.json` declares. Never reach into another package with a
  relative path; import it by name through its `exports`.
- **Contracts first.** A feature that crosses contexts starts with a change in `packages/contracts`
  (schema or HttpApi endpoint), then each context implements its side. Don't share logic across
  contexts any other way; duplicating small logic is preferred over sharing it.

## Conventions

- **kebab-case everywhere**: folders, files (including `.vue`), `exports` subpaths
  (`unicorn/filename-case`). Identifiers stay idiomatic TS (`LinksRepo`, `<LinkCard />`).
- **Explicit `exports` is the public API.** List every public module, no wildcards; anything not
  listed is private, so no `internal/` folders.
- **No barrels.** No `index.ts` that re-exports:
  `import * as Link from "@stash/contracts-domain/link"`.
- **`"sideEffects": false`** in every package.
- **Just-in-time packages.** `exports` point at `.ts` / `.vue` source; the consumer bundles them;
  no build step, no `dist/`.
- **Effect-style modules.** One concern per module. Import domain modules as namespaces.
- **By use case, not file type.** Flat until more than about 5-7 files, then one folder per scenario
  (`list/`, `details/`). No `utils/`, `helpers/`, `services/` or `components/` dumps.
- **`<concept>-<role>` file names:** `links-repo.ts`, `save-link.ts`, `links-list-page.vue`,
  `link-details-atoms.ts`, `links-repo.test.ts`.
- **`import/no-cycle`** is on.

## Users

A Stash has an owner and invited members; every row of user data belongs to one of them
([docs/architecture.md](docs/architecture.md#users)).

- **Every query names its user.** A table with user data has `user_id`; a repo method requires
  `CurrentUser` (`@stash/contracts-api/security`) and filters on it. Never add a query, vector query,
  R2 key listing or event without it, and never take a user id from a request body.
- **Another user's thing does not exist.** The answer is the one for a missing id (404), with
  nothing of theirs in it.
- **A new endpoint gets a case** in `packages/backend/server/test/user-isolation.test.ts`, which
  fails until it has one.

## Platform rule

Only a context's `platform` package (`packages/<context>/platform`) may touch runtime globals:
`window`, `document`, `localStorage`, `sessionStorage`, `indexedDB`, `navigator`, `fetch`, `chrome`,
`browser` (oxlint `no-restricted-globals`; `.vue` templates exempt). Feature code depends on Effect
services from `platform`; apps provide the live layers, tests in-memory ones (`./testing` of each
platform package). mac-agent and migrate have no platform package: they keep Node APIs at their
edges behind services. `apps/landing/src` and `scripts` are the one other exception (the page's own
DOM code).

## Effect v4

- `effect@4.0.6`, pinned exactly through the catalog together with `@effect/*` at the same version.
  Never bump one `@effect/*` package alone.
- Much of what v3 kept in `@effect/platform` (HTTP, HttpApi, …) is under `effect/unstable/*`, which
  **may break in minor releases**: treat any upgrade as deliberate and run the full check.
- v4 APIs differ from v3 (and from most examples and model memory). Verify names and signatures
  against the `.d.ts` files in `node_modules/effect`.
- Test Effect code with `@effect/vitest` (`it.effect`), dependencies as Layers.

## Public repo hygiene

- The repo is public. Never commit secrets, tokens, account IDs, domains, real e-mail addresses or
  logins. Personal values come from env (the owner's address is `OWNER_EMAIL`). The one exception,
  committed at the owner's request in `alchemy.run.ts`, is the prod domain: `seelater.link` (landing
  page, `LANDING_DOMAIN`) with `app.seelater.link` (app, `/api`, `/mcp`), and the former prod
  hostname `stash.mikitahimpel.com`, which redirects there. The README, `docs/deploy.md` and
  `apps/ios/project.yml` name them too. No other domain, never the account's `workers.dev` subdomain.
- Never hardcode, log or print secret values: command output, test snapshots, error messages.
- User data never enters git. Fixtures are synthetic: invented URLs (`https://example.com/...`),
  titles and devices. Migration dumps go to the gitignored `data/` folder.
- `.alchemy/`, `.wrangler/` and `.env*` are gitignored (except `.env.example`). Keep them that way.

## Secrets

- Project secrets live in the Proton Pass vault **`Stash`**, one item per service, fields named
  after the env var they feed.
- A reference is `pass://Stash/<item title>/<field>`, matching the item title and field name
  **exactly, case-sensitive** (the item is `Anthropic`, not `anthropic`).
- The committed root `.env.example` holds the references. Copy it to `.env` (gitignored, must stay
  so). Both hold only `pass://` references, never values.

  | Env var | Reference | Status |
  |---|---|---|
  | `ANTHROPIC_API_KEY` | `pass://Stash/Anthropic/api_key` | item exists |
  | `CLOUDFLARE_ACCOUNT_ID` | `pass://Stash/Cloudflare/account_id` | item exists |
  | `CLOUDFLARE_API_TOKEN` | `pass://Stash/Cloudflare/api_token` | item exists |
  | `SESSION_SECRET` | `pass://Stash/app/session_secret` | planned |
  | `STASH_API_URL` | `pass://Stash/migrate/api_url` | planned |
  | `STASH_API_TOKEN` | `pass://Stash/migrate/api_token` | planned |
  | `GOOGLE_CLIENT_ID` | `pass://Stash/Google/CLIENT_ID` | item exists (Sign in with Google) |
  | `GOOGLE_CLIENT_SECRET` | `pass://Stash/Google/CLIENT_SECRET` | item exists (Sign in with Google) |
  | `APPLE_TEAM_ID` | `pass://Stash/Apple/APPLE_TEAM_ID` | item exists (iPhone app signing, apple-app-site-association) |
  | `ASC_KEY_ID` | `pass://Stash/Apple/ASC_KEY_ID` | planned field (App Store Connect API key, `release-ios`) |
  | `ASC_ISSUER_ID` | `pass://Stash/Apple/ASC_ISSUER_ID` | planned field (App Store Connect API key) |
  | `ASC_KEY_P8` | `pass://Stash/Apple/ASC_KEY_P8` | planned field (the key's `.p8` contents) |
  | `WEB_EXT_API_KEY` | `pass://Stash/AMO/jwt_issuer` | planned (extension signing) |
  | `WEB_EXT_API_SECRET` | `pass://Stash/AMO/jwt_secret` | planned (extension signing) |

- `Anthropic` and `Cloudflare` are all a deploy needs ([docs/deploy.md](docs/deploy.md)); `Google`
  (fields upper case: `CLIENT_ID`, `CLIENT_SECRET`) turns on Sign in with Google; `Apple` holds the
  Team ID the iPhone app is signed with. No value from them (Cloudflare account id, etc.) may appear
  in a committed file.
- `OWNER_EMAIL` is not a secret and has no vault item, but it is personal: set it in your own `.env`
  or shell, never in a committed file ([docs/deploy.md](docs/deploy.md)).
- **Planned items (`app`, `migrate`, `AMO`) do not exist in the vault yet**; their titles are
  placeholders and stay commented out in `.env.example`. When an item is created, uncomment its
  lines, change the reference to the real title (case-sensitive) and update this table.
- To run a command that needs secrets, set `PROTON_PASS_AGENT_REASON` to a short reason and use
  `pp run`:

  ```sh
  PROTON_PASS_AGENT_REASON="classifier smoke test" pp run --env-file .env -- <cmd>
  ```

- A new secret gets an item (or a field on the service's item) in `Stash`, plus a line in
  `.env.example` and in this table.
