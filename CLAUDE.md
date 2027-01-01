# CLAUDE.md — SeeLater (repo root)

SeeLater collects links and open tabs from every device into one searchable, AI-organized store.
Design: [docs/architecture.md](docs/architecture.md). Each context adds rules in its own
`CLAUDE.md`; never read another context's code or `CLAUDE.md`.

## Repo map

```
apps/        bin: entry points only (wiring, configs, manifests, migrations); tests only in smoke/ and e2e/
  api/ mcp/ web/ extension/ mac-agent/ migrate/ codegen/ ios/ landing/ app-store/
               (each has CLAUDE.md or README.md)
packages/    lib: all the code, each package with its unit tests
  contracts/ backend/ mcp/ web/ extension/ migrate/ mac-agent/ ios/ (Swift, outside pnpm) config/
release/     scripts behind `nix run .#release-ios` and `nix run .#deploy` (see flake.nix)
docs/        architecture.md, contributing.md (add a package), deploy.md, native.md
```

- Apps are bin, packages are lib. If a file in an app needs a unit test, move it to a package.
  An app keeps only smoke tests (`apps/<app>/smoke/`) and e2e tests (`apps/<app>/e2e/`; in
  `apps/ios` XCUITests only). `pnpm check:app-tests` enforces this before every `test`.
- Workspace globs: `apps/*`, `packages/*/*`. Packages are never nested.

## Commands

```sh
nix develop                                                                # dev shell (flake.nix)
pnpm install
pnpm turbo run lint format:check typecheck test --filter=...[origin/main]  # before every commit
pnpm turbo run lint format:check typecheck test                            # everything (CI)
pnpm --filter @seelater/<package> test                                        # one package
pnpm format                                                                # oxfmt --write
pnpm dev:api                                                               # api + D1 + Queue + web via Alchemy, no credentials
pnpm dev:web                                                               # Vite on 0.0.0.0:5173
pnpm codegen                                                               # Swift client into packages/ios/api (before Swift builds)
pnpm check:app-tests
nix run .#deploy                                                           # prod deploy from origin/main (--plan to preview)
nix run .#release-ios                                                      # TestFlight from origin/main (--no-upload)
```

- Lint `oxlint`; format `oxfmt` (`printWidth` 100, not Markdown); typecheck `tsc` (TypeScript 7),
  or `vue-tsc` (TypeScript 6, `catalog:vue`) with `.vue` files; tests Vitest. Every package defines
  `lint`, `format:check`, `typecheck`, `test`.
- Tools are defined once in `flake.nix` (Node, `xcodegen`, `gh`, `jq`; `xcodeVersion` names Xcode).
  Add a tool there, never as a README step; npm tools go in the catalog.
- Versions come from the pnpm catalog: `"catalog:"`, never a literal.
- `cf` (`pnpm exec cf`) for one-off D1/DNS commands; deploys and dev use Alchemy. No Wrangler.

## Resource limits

- Turbo: 4 tasks (`"concurrency": "4"` in `turbo.json`).
- Vitest: 2 workers (`maxWorkers: 2` in `@seelater/config-vitest`; the root config too).
- Agents must not raise these caps, and must not run full-repo runs in parallel. Prefer
  `--filter=...[origin/main]`.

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
| `apps/landing` | none (only `config/*`) |
| `apps/app-store` | none (only `config/*`) |
| `packages/ios/*` (Swift) | each other; reads only the generated sources |
| `apps/ios` (Swift) | `packages/ios/*` |
| `packages/config/*` | none (dev tooling) |

- Names carry the context prefix: `@seelater/contracts-*`, `backend-*`, `mcp-*`, `web-*`, `ext-*`,
  `migrate-*`, `mac-agent-*`, `config-*`. oxlint's `no-restricted-imports` enforces it.
- Import only what `package.json` declares, by name through `exports`; never by relative path
  into another package.
- **One look.** Colours (light and dark), radii, type scale, spacing and motion for the web app
  and the landing live in `@seelater/config-design-tokens` (`--sl-*` CSS properties, values from
  the iPhone app; its README maps them). Change a value there, not in a context's stylesheet.
- **Contracts first.** A cross-context feature starts with a change in `packages/contracts`;
  each context then implements its side. Share nothing else; duplicating small logic is preferred.

## Conventions

- kebab-case for folders, files (`.vue` too) and `exports` subpaths (`unicorn/filename-case`).
- Explicit `exports` (no wildcards) is the public API; no `internal/` folders; no barrels.
- `"sideEffects": false`; just-in-time packages: `exports` point at `.ts` / `.vue` source, no build.
- One concern per module; import domain modules as namespaces.
- By use case: flat until about 5-7 files, then one folder per scenario. No `utils/`, `helpers/`,
  `services/`, `components/` dumps.
- File names are `<concept>-<role>`: `links-repo.ts`, `save-link.ts`, `links-list-page.vue`.
- `import/no-cycle` is on.

## Users

Every row of user data belongs to one user ([docs/architecture.md](docs/architecture.md#users)).

- **Every query names its user.** Tables with user data have `user_id`; repo methods require
  `CurrentUser` (`@seelater/contracts-api/security`) and filter on it. Same for vector queries, R2
  key listings and events. Never take a user id from a request body.
- **Another user's thing does not exist:** answer 404, with nothing of theirs in it.
- **A new endpoint gets a case** in `packages/backend/server/test/user-isolation.test.ts`, which
  fails until it has one.

## Platform rule

Only a context's `platform` package (`packages/<context>/platform`) may touch `window`,
`document`, `localStorage`, `sessionStorage`, `indexedDB`, `navigator`, `fetch`, `chrome`,
`browser` (`no-restricted-globals`; `.vue` templates exempt). Feature code uses Effect services
from `platform`; apps provide live layers, tests in-memory ones (`./testing`). mac-agent and
migrate have no platform package: Node APIs stay at their edges behind services. `apps/landing`
(`src`, `scripts`) uses `window` and `document` directly.

## Effect v4

- `effect@4.0.6` with `@effect/*` at the same version, pinned exactly in the catalog. Never bump
  one alone; an upgrade is deliberate and gets the full check.
- `effect/unstable/*` (HTTP, HttpApi) may break in minor releases. v4 differs from v3: verify
  names against `node_modules/effect` `.d.ts` files.
- Test with `@effect/vitest` (`it.effect`), dependencies as Layers.

## Public repo hygiene

- The repo is public: no secrets, tokens, account IDs, domains, real e-mails or logins. Personal
  values come from env (`OWNER_EMAIL`). Only these domains are committed (in `alchemy.run.ts`,
  README, `docs/deploy.md`, `apps/ios/project.yml`): `seelater.link` (landing, `LANDING_DOMAIN`),
  `app.seelater.link` (app, `/api`, `/mcp`) and the old `stash.mikitahimpel.com` (redirects).
  Never the account's `workers.dev` subdomain.
- Never hardcode, log or print secret values (command output, snapshots, error messages).
- User data never enters git. Fixtures are synthetic (`https://example.com/...`). Migration dumps
  go to the gitignored `data/`.
- `.alchemy/`, `.wrangler/`, `.env*` stay gitignored (except `.env.example`).

## Secrets

- Secrets live in Proton Pass vault **`SeeLater`**, one item per service, fields named after the env
  var. A reference is `pass://SeeLater/<item title>/<field>`, case-sensitive and exact.
- Root `.env.example` holds the references; copy it to the gitignored `.env`. Both hold only
  `pass://` references.

  | Env var | Reference | Status |
  |---|---|---|
  | `ANTHROPIC_API_KEY` | `pass://SeeLater/Anthropic/api_key` | item exists |
  | `CLOUDFLARE_ACCOUNT_ID` | `pass://SeeLater/Cloudflare/account_id` | item exists |
  | `CLOUDFLARE_API_TOKEN` | `pass://SeeLater/Cloudflare/api_token` | item exists |
  | `SESSION_SECRET` | `pass://SeeLater/app/session_secret` | planned |
  | `STASH_API_URL` | `pass://SeeLater/migrate/api_url` | planned |
  | `STASH_API_TOKEN` | `pass://SeeLater/migrate/api_token` | planned |
  | `GOOGLE_CLIENT_ID` | `pass://SeeLater/Google/CLIENT_ID` | item exists (Sign in with Google) |
  | `GOOGLE_CLIENT_SECRET` | `pass://SeeLater/Google/CLIENT_SECRET` | item exists (Sign in with Google) |
  | `APPLE_TEAM_ID` | `pass://SeeLater/Apple/APPLE_TEAM_ID` | item exists (iPhone signing, apple-app-site-association) |
  | `ASC_KEY_ID` | `pass://SeeLater/Apple/ASC_KEY_ID` | planned field (App Store Connect key, `release-ios`) |
  | `ASC_ISSUER_ID` | `pass://SeeLater/Apple/ASC_ISSUER_ID` | planned field |
  | `ASC_KEY_P8` | `pass://SeeLater/Apple/ASC_KEY_P8` | planned field (the `.p8` contents) |
  | `SENTRY_DSN` | `pass://SeeLater/Sentry/dsn` | item exists (iPhone crash reporting, `docs/sentry.md`) |
  | `SENTRY_AUTH_TOKEN` | `pass://SeeLater/Sentry/auth_token` | item exists (dSYM upload, `release-ios`) |
  | `SENTRY_ORG` | `pass://SeeLater/Sentry/org` | item exists (organization slug) |
  | `SENTRY_PROJECT` | `pass://SeeLater/Sentry/project` | item exists (project slug) |
  | `WEB_EXT_API_KEY` | `pass://SeeLater/AMO/jwt_issuer` | item exists (extension signing, unlisted on AMO) |
  | `WEB_EXT_API_SECRET` | `pass://SeeLater/AMO/jwt_secret` | item exists (extension signing, unlisted on AMO) |

- A deploy needs `Anthropic` and `Cloudflare` ([docs/deploy.md](docs/deploy.md)). None of their
  values may appear in a committed file.
- `OWNER_EMAIL` is personal, not a secret: set it in your own `.env` or shell only.
- Planned items stay commented out in `.env.example`; when one is created, uncomment it, match the
  real title exactly and update this table.
- Run secret-needing commands with a reason set:

  ```sh
  PROTON_PASS_AGENT_REASON="classifier smoke test" pp run --env-file .env -- <cmd>
  ```

- A new secret gets a vault item or field, a line in `.env.example` and a row here.
