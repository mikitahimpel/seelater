# CLAUDE.md — apps/extension

Root [CLAUDE.md](../../CLAUDE.md) and [packages/extension/CLAUDE.md](../../packages/extension/CLAUDE.md) first.

WXT shell of the Zen / Firefox extension, its Chrome build and its Safari build: manifest, background entrypoint,
entrypoints mounting the popup, options and "Save all & close" pages, command bindings. Wires
`packages/extension/*` to the live `@seelater/ext-platform` layers; no feature logic or pages.

- Dependencies: `contracts-*`, `ext-*`, `config-*` (dev), catalog packages (`wxt`). Never
  `backend-*`, `mcp-*`, `web-*`.
- tsconfig `@seelater/config-tsconfig/extension.json`; with `.vue` files `vue-tsc` and
  `"typescript": "catalog:vue"`.
- `browser.*` goes through platform services; WXT-generated code is the only exception.

## Rules

- Firefox/Zen first. Chrome (`build:chrome` → `.output/chrome-mv3/`) is MV3: its own manifest in
  `wxt.config.ts` (`action`, `_execute_action`, service worker, `tabGroups`, no
  `contextualIdentities`). It is the same code: `ext-platform/browser-global` aliases `chrome` as
  `browser`, tab groups are spaces. `host_permissions` is the baked origin, else all http(s).
- Safari build (`build:safari` → `.output/safari-mv2/`, run by `apps/ios`' `SeeLaterSafari` target):
  `wxt.config.ts` gives it its own manifest (no pages, hotkeys, toolbar button; `nativeMessaging`),
  each page's `index.html` excludes it (`<meta name="manifest.exclude" content="['safari']" />`),
  `entrypoints/background.ts` runs only `safariLayer` on `Live.layerSafari` with
  `persistent: { safari: false }`.
- The deploy sets `STASH_WEB_ORIGIN`; `wxt.config.ts` bakes it in (`@seelater/ext-build/build-origin`)
  and `entrypoints/options/main.ts` hands it to `@seelater/ext-options`. Never commit an address; with
  no variable the options page asks for one.
- A fresh install opens the options page (`firstRun` in `entrypoints/background.ts`).
- Page rules: [Pages](../../packages/extension/CLAUDE.md#pages).
- Icons: `scripts/icons.ts` draws `public/icon/<size>.png` from `@seelater/ext-look`'s
  `seelater-mark.svg` (16 and 32 from `seelater-mark-sm.svg`); `wxt.config.ts` lists them. Never export
  by hand ([docs/design.md](../../docs/design.md#logo)).

## Layout

- `wxt.config.ts`, `entrypoints/background.ts`; each page is
  `entrypoints/<popup|options|save-all-and-close>/` with only `index.html` and `main.ts`.
  `assets/svg-module.d.ts` types SVG imports and `import.meta.env`.
- `preview/popup/`, `preview/options/`: pages over made-up states for screenshots; not entrypoints.
- Smoke tests only: `smoke/background.test.ts` (layers on `@seelater/ext-platform/testing`),
  `smoke/wxt-config.test.ts` (origin from env).

## Commands ([README.md](README.md))

| Script | Does |
|---|---|
| `build` | Firefox zip in `.output/` |
| `build:chrome` | Chrome zip in `.output/`; `build:chrome:unpacked`, `dev:chrome` |
| `build:safari` | unpacked Safari build for `apps/ios` |
| `package:xpi <out.xpi>` | the `.xpi` the web app serves; signed when the AMO key is in env (`scripts/package-xpi.ts`) |
| `icons` | icons into `public/icon/` |
| `screenshots`, `screenshots:options` | `docs/screenshots/extension-{popup,options}-*.png` |
| `dev` | WXT dev server on `0.0.0.0` |

WXT: auto-imports are off (`imports: false`) and a `config:resolved` hook turns off unimport's
rewriting (it breaks `browser.*` in `@seelater/ext-platform`); import `defineBackground` etc. from
`wxt/utils/*`. `.output/` and `.wxt/` are gitignored.
