# CLAUDE.md — packages/extension

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is `apps/extension`
([CLAUDE.md](../../apps/extension/CLAUDE.md)). Prefix is `ext-`, not `extension-`.

## Packages

| Package | Name | Contents |
|---|---|---|
| `capture/` | `@stash/ext-capture` | Hotkey save of the current tab, "Save all & close" and its confirmation page (`save-all-and-close-page.vue`, `save-all-and-close-actions`) |
| `popup/` | `@stash/ext-popup` | Toolbar popup: logic (`popup-view`, `save-page`, `open-stash`, `popup-link`), page (`popup-page.vue`, `popup-actions`), look (`tokens.css`, logo SVGs). Not connected / Reconnect when the api rejects the token (`takeConnectRequest`) |
| `options/` | `@stash/ext-options` | Options page: pairing (`pair-extension`), token by hand (`save-config`), connection state (`options-view`), `options-actions` |
| `tab-sync/` | `@stash/ext-tab-sync` | Open-tab snapshots to the API: debounced 1.5 s, sent when the hash changed, every 5 min, retry alarm; private windows left out |
| `device-commands/` | `@stash/ext-device-commands` | Poll and run remote commands (`close-tab`, `open-url` via `OpenInSpace`); `device-mode` (`view` refuses every command, acked `failed`) |
| `build/` | `@stash/ext-build` | Build computations without browser or Node APIs: `build-origin`, `xpi-version`, `xpi-info` |
| `platform/` | `@stash/ext-platform` | `browser.*` services, api client, `host-app` (native messages, `ExtensionConfig.layerHostApp`), `browser-spaces` (`SpaceOf`, `OpenInSpace`), `./testing` |

## Dependencies

- May depend on `@stash/contracts-*` (API through `HttpApiClient` from `@stash/contracts-api`, built
  in `@stash/ext-platform`; schemas from `@stash/contracts-domain`), `@stash/ext-*`,
  `@stash/config-*` (dev), catalog packages.
- Never `@stash/backend-*`, `@stash/mcp-*`, `@stash/web-*` (oxlint enforces).
- tsconfig: `@stash/config-tsconfig/extension.json` plus `@types/firefox-webext-browser`
  (`catalog:`). `@stash/ext-build` uses `base.json`. Packages with `.vue` files typecheck with
  `vue-tsc` and `"typescript": "catalog:vue"` (see `packages/config/oxlint/README.md`).

## Rules

- Only `@stash/ext-platform` touches `browser`, `chrome`, `fetch` and other runtime globals. Browser
  differences live only there.
- Features depend on platform services, never `browser.*`.
- A save and a tab report carry the tab's space from `SpaceOf`; features never read workspaces or
  tab groups.
- Background work runs on alarms (platform `alarms`), not `setInterval`: event pages get suspended.
- The API token comes from extension storage (options page; in Safari, from the iPhone app). Never
  hardcode it or commit a Stash address: the build gets it from env (`@stash/ext-build/build-origin`).

## Safari on iPhone

`apps/extension` builds for Safari (`build:safari`); `apps/ios` embeds it. Only tab sync runs
(`Live.layerSafari`); no pages, hotkeys or commands.

- Config: `ExtensionConfig.layerHostApp` asks the app on every `get`
  (`HostApp.request({ type: "stash/config" })`), stores nothing. Answer is
  `{ state: "signed-in", apiBaseUrl, deviceToken }` (the app's `ios` device token) or
  `{ state: "signed-out" }` (`Missing`). `set` fails with `Managed`; `clear` does nothing.
- Feature-detect missing APIs (tab groups, containers, some events) in `platform` only.
- The background page is not persistent: `Tabs.wakeOnTabChanges` registers listeners synchronously
  at the top of the entrypoint.

## Pages

Popup, options and "Save all & close" are `.vue` files in their packages; app entrypoints only
build the runtime and mount them. A page shows state and calls its `actions` (each runs the
package's effects on a `ManagedRuntime`).

- Options page: pairing with the web app (`pair-extension.ts`: one-time code,
  `/connect/extension?code=…`, `pairings.claim`). Normal path is one **Connect to Stash** button;
  another address behind "Use a different Stash", token by hand behind that. Token goes to platform
  `storage`. Once connected, a segmented control sets View only or Control browser through
  `PATCH /devices/:id`. Disconnecting asks first.
- Options page uses no default browser controls: buttons and fields take the tactile classes of
  `popup/src/tokens.css`.
- The popup pairs nothing: "Connect this browser" / "Reconnect" opens the options page, which starts
  pairing at once.
- A post on X (`link.post`) is a recent row in a post's order, as in the web Inbox ("Media rows" in
  [docs/design.md](../../docs/design.md)): author line, then the words on two lines; preview is the
  first photo or video poster, else the site's initial. Unreadable post: `Post unavailable`. Remote
  pictures: lazy, `referrerpolicy="no-referrer"`. Popup max height 600px (Firefox); the recent list
  scrolls vertically inside.
- Removing a link is a hard delete. The popup never focuses Undo or Remove, offers one-click Undo
  only for a link its own Save created (`created: true`), and asks before removing any other.
- `popup/src/tokens.css` copies the web design tokens (`packages/web/ui/src/styles.css`); keep in
  step by hand, never import `@stash/web-*`. Light/dark follow `prefers-color-scheme`; the options
  page imports `@stash/ext-popup/tokens.css`.
- Logo is the Well mark ([docs/design.md](../../docs/design.md#logo)). `popup/src/stash-mark.svg`
  and `stash-mark-sm.svg` copy the web kit's; `apps/extension/scripts/icons.ts` draws icons from them.

## Testing

Vitest with `@effect/vitest`; provide the feature layer plus `@stash/ext-platform/testing` with
synthetic tabs and URLs; assert calls and state.

- One page test per page, in happy-dom over fake `actions`: `popup/test/popup-page.test.ts` (focus,
  deliberate remove click, post row) and `options/test/options-page.test.ts` (one button, no field,
  confirm before disconnect).
- `options/test/options-actions.test.ts` walks the pairing round trip on the in-memory platform.
