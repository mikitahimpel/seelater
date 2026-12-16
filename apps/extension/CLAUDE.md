# CLAUDE.md — apps/extension

Read the root [CLAUDE.md](../../CLAUDE.md) and
[packages/extension/CLAUDE.md](../../packages/extension/CLAUDE.md) first.

WXT shell of the Zen / Firefox extension and its Safari build: manifest, background entrypoint,
entrypoints that mount the popup, options and "Save all & close" pages, command bindings. It wires
`packages/extension/*` to the live `@stash/ext-platform` layers. No feature logic, no pages.

## Dependencies

- `@stash/contracts-*`, `@stash/ext-*`, `@stash/config-*` (dev), catalog packages (`wxt`).
- Never `@stash/backend-*`, `@stash/mcp-*`, `@stash/web-*` (oxlint enforces).
- tsconfig `@stash/config-tsconfig/extension.json`; with `.vue` files use `vue-tsc` and
  `"typescript": "catalog:vue"`.
- `browser.*` goes through platform services; WXT-generated code is the only exception.

## Rules

- Firefox/Zen first; no Chrome-only manifest features.
- Safari build (`build:safari` → `.output/safari-mv2/`, run by `apps/ios`' `StashSafari` target):
  `wxt.config.ts` gives it its own manifest (no pages, hotkeys, toolbar button; `nativeMessaging`),
  each page's `index.html` excludes it (`<meta name="manifest.exclude" content="['safari']" />`),
  `entrypoints/background.ts` runs only `safariLayer` on `Live.layerSafari` with
  `persistent: { safari: false }`.
- The deploy sets `STASH_WEB_ORIGIN`; `wxt.config.ts` bakes it in (`@stash/ext-build/build-origin`)
  and `entrypoints/options/main.ts` hands it to `@stash/ext-options`. Never commit an address; no
  variable means the options page asks for one.
- A fresh install opens the options page (`firstRun` in `entrypoints/background.ts`).
- Pages and their rules live in `packages/extension/*`
  ([Pages](../../packages/extension/CLAUDE.md#pages)).
- Icons: `scripts/icons.ts` draws `public/icon/<size>.png` from `@stash/ext-popup`'s
  `stash-mark.svg` (16 and 32 from `stash-mark-sm.svg`); `wxt.config.ts` lists them. Never export by
  hand ([docs/design.md](../../docs/design.md#logo)).

## Layout

- `wxt.config.ts`, `entrypoints/background.ts`; each page is `entrypoints/<popup|options|save-all-and-close>/`
  with only `index.html` and `main.ts`. `assets/svg-module.d.ts` types SVG imports and
  `import.meta.env`.
- `preview/popup/`, `preview/options/`: pages over made-up states for screenshots; not entrypoints.
- Tests are smoke only ([docs/architecture.md](../../docs/architecture.md#tests-in-apps)):
  `smoke/background.test.ts` (layers on `@stash/ext-platform/testing`), `smoke/wxt-config.test.ts`
  (origin from env). Everything else is tested in `packages/extension/*`.

## Commands

See [README.md](README.md).

| Script | Does |
|---|---|
| `build` | Firefox zip in `.output/` |
| `build:safari` | unpacked Safari build for `apps/ios` |
| `package:xpi <out.xpi>` | the `.xpi` the web app serves; signed when the AMO key is in env (`scripts/package-xpi.ts`) |
| `icons` | icons into `public/icon/` |
| `screenshots`, `screenshots:options` | `docs/screenshots/extension-{popup,options}-*.png` |
| `dev` | WXT dev server on `0.0.0.0` |

## WXT notes

- Auto-imports are off (`imports: false`) and a `config:resolved` hook turns off unimport's
  rewriting, which would turn `browser.*` in `@stash/ext-platform` into an unresolvable `wxt/browser`
  import. Import `defineBackground` etc. from `wxt/utils/*`.
- `.output/` and `.wxt/` are generated and gitignored.
