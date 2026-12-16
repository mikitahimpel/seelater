# CLAUDE.md — apps/web

Read the root [CLAUDE.md](../../CLAUDE.md) and [packages/web/CLAUDE.md](../../packages/web/CLAUDE.md) first.

Entry of the Vue 3 SPA on Workers Static Assets: `src/main.ts`, the Vite config, the Tailwind
entry, the PWA manifest and icons, and the `Web` Worker. It mounts `@stash/web-shell` and holds no
feature or shell logic. `scripts/` holds thin entries for the checks in `@stash/web-checks`.

## Depends on

`@stash/contracts-*`, `@stash/web-*`, `@stash/config-*`, catalog packages. Never `@stash/backend-*`,
`@stash/mcp-*` or `@stash/ext-*` (oxlint). tsconfig base `@stash/config-tsconfig/web.json`
(`vue-tsc`, `"typescript": "catalog:vue"`). Runtime globals stay in `@stash/web-platform`.

## Rules

- Dev server is `vite --host 0.0.0.0`. Extra allowed hosts go in `STASH_DEV_ALLOWED_HOSTS`
  (comma-separated, read by `vite.config.ts`). Never hardcode machine names.
- The api is same-origin under `/api` ([docs/deploy.md](../../docs/deploy.md#same-origin-api)).
  The api base URL defaults to `/api`; `VITE_API_BASE_URL` overrides it. Vite dev and preview
  proxy `/api` (WebSockets too) to `STASH_DEV_API_URL` (default `http://localhost:8787`).
- `src/web-worker.ts` is the `Web` Worker. It runs first for every path but `/assets/*` and
  `/downloads/*`:
  - `/api`, `/api/*` go to the api through the `API` binding, prefix stripped, on any host.
  - With a custom domain, the MCP paths (`/mcp`, `/authorize`, `/token`, `/register`,
    `/.well-known/oauth-*`) go to the mcp Worker through `MCP`, and a GET on the old `*.workers.dev`
    host gets a 301 ([docs/deploy.md](../../docs/deploy.md#custom-domain)).
  - On every host it answers `/.well-known/apple-app-site-association` itself (404 without a valid
    Team ID).
  - Everything else goes to `ASSETS`.
  - Never add an SPA route under an MCP path (`smoke/web-worker.test.ts`). A Workers entry exports
    only `default` and types.
- `scripts/<check>.ts` only call `run(appDir)` of a `@stash/web-checks` module. Script names:
  `screenshots`, `audit:layout`, `walk:connect`, `walk:sign-in`, `check:tab-switch`,
  `check:loading`, `check:live-updates`, `check:live`. See
  [packages/web/CLAUDE.md](../../packages/web/CLAUDE.md#checks).

## Tests

Smoke tests of this app's own files: `web-worker`, `styles` (the `@source` list against
`dependencies`), `brand-icons`, `build-memo`, `feature-classes`. Shell behavior is tested in
`@stash/web-shell`, features in their packages.

## Files

- `src/main.ts`: builds the registry and router, mounts the theme and live link updates, preloads
  the header tabs when idle.
- `src/styles.css`: kit styles, plus every `@stash/web-*` package with templates under `@source`.
- `scripts/brand-icons.ts` (`pnpm --filter @stash/web icons`): draws every icon from the kit's logo
  SVGs ([docs/design.md](../../docs/design.md#logo)). Never export an icon by hand.
- `scripts/build-memo.ts`: the `memo.include` globs of the `Web` resource (`@stash/web/build-memo`,
  for `alchemy.run.ts`). A `../` glob is not filtered by `.gitignore`, so name real inputs. Add a
  glob when `build:deploy` reads a new place.
- `vite.config.ts` also publishes `docs/ios-shortcut.md` and `docs/mcp-connector.md` at `/docs/*`.
- `public/manifest.webmanifest`, `public/favicon.svg`, `public/icons/*`.
