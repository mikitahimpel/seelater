# CLAUDE.md — apps/web

Root [CLAUDE.md](../../CLAUDE.md) and [packages/web/CLAUDE.md](../../packages/web/CLAUDE.md) first.

Entry of the Vue 3 SPA on Workers Static Assets: `src/main.ts`, Vite config, Tailwind entry, PWA
manifest and icons, the `Web` Worker. Mounts `@seelater/web-shell`; no feature or shell logic.
`scripts/` holds thin entries for `@seelater/web-checks`.

- Dependencies: `contracts-*`, `web-*`, `config-*`, catalog packages. Never `backend-*`, `mcp-*`,
  `ext-*`. tsconfig `@seelater/config-tsconfig/web.json` (`vue-tsc`, `catalog:vue`).

## Rules

- Dev server `vite --host 0.0.0.0`; extra hosts in `SEELATER_DEV_ALLOWED_HOSTS` (comma-separated).
  Never hardcode machine names.
- The api is same-origin under `/api` ([docs/deploy.md](../../docs/deploy.md#same-origin-api)); base
  URL defaults to `/api`, `VITE_API_BASE_URL` overrides. Vite dev and preview proxy `/api`
  (WebSockets too) to `SEELATER_DEV_API_URL` (default `http://localhost:8787`).
- `src/web-worker.ts` runs first for every path but `/assets/*` and `/downloads/*`:
  - `/api`, `/api/*`: to the api through the `API` binding, prefix stripped, any host.
  - With a custom domain: MCP paths (`/mcp`, `/authorize`, `/token`, `/register`,
    `/.well-known/oauth-*`) to the mcp Worker through `MCP`; a GET on the old `*.workers.dev` host
    gets a 301 ([docs/deploy.md](../../docs/deploy.md#custom-domain)).
  - `/.well-known/apple-app-site-association` answered itself on every host (404 without a valid
    Team ID).
  - Everything else: `ASSETS`.
  - Never add an SPA route under an MCP path (`smoke/web-worker.test.ts`). A Workers entry exports
    only `default` and types.
- `scripts/<check>.ts` only call `run(appDir)` of a `@seelater/web-checks` module; scripts listed in
  [packages/web/CLAUDE.md](../../packages/web/CLAUDE.md#checks).

## Tests

Smoke tests of this app's files: `web-worker`, `styles` (`@source` list against `dependencies`),
`brand-icons`, `build-memo`, `feature-classes`, `untranslated-text` (no English in feature and kit
templates and code; a package not yet moved to the catalog is listed as pending), `og-tags` (the
share card, image from the landing). Shell and features are tested in their packages.

## Files

- `src/main.ts`: registry, router, theme, live link updates, idle preload of header tabs.
- `src/styles.css`: kit styles plus every `@seelater/web-*` package with templates under `@source`.
- `scripts/brand-icons.ts` (`pnpm --filter @seelater/web icons`): draws every icon from the kit's
  logo SVGs ([docs/design.md](../../docs/design.md#logo)); never export an icon by hand.
- `scripts/build-memo.ts`: `memo.include` globs of the `Web` resource (`@seelater/web/build-memo`, for
  `alchemy.run.ts`). A `../` glob is not filtered by `.gitignore`: name real inputs, and add a glob
  when `build:deploy` reads a new place.
- `vite.config.ts` also publishes `docs/ios-shortcut.md` and `docs/mcp-connector.md` at `/docs/*`.
- `public/manifest.webmanifest`, `public/favicon.svg`, `public/icons/*`.
