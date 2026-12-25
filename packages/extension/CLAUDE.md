# CLAUDE.md — packages/extension

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: [apps/extension](../../apps/extension/CLAUDE.md).
Prefix is `ext-`, not `extension-`.

## Packages (`@seelater/ext-<dir>`)

| Dir | Contents |
|---|---|
| `capture/` | hotkey save, "Save all & close" and its page (`save-all-and-close-page.vue`, `-actions`) |
| `popup/` | toolbar popup: logic (`popup-view`, `save-page`, `open-seelater`, `popup-link`), `popup-page.vue`, `popup-actions`; "Reconnect" when the api rejects the token |
| `look/` | the look both pages share: `tokens.css` (with the Geist font), the logo SVGs, `skeleton.vue` (loading placeholders) |
| `options/` | pairing (`pair-extension`), token by hand (`save-config`), `options-view`, `options-actions` |
| `tab-sync/` | tab snapshots: debounced 1.5 s, sent when the hash changed, every 5 min, retry alarm; private windows left out |
| `device-commands/` | poll and run remote commands (`close-tab`, `open-url` via `OpenInSpace`); `device-mode` (`view` refuses all, acked `failed`) |
| `build/` | pure build computations: `build-origin`, `xpi-version`, `xpi-info` |
| `platform/` | `browser.*` services, api client, `host-app` (`ExtensionConfig.layerHostApp`), `browser-spaces` (`SpaceOf`, `OpenInSpace`), `./testing` |

## Dependencies

- `contracts-*` (`HttpApiClient` built in `ext-platform`), `ext-*`, `config-*` (dev), catalog
  packages. Never `backend-*`, `mcp-*`, `web-*`.
- tsconfig `@seelater/config-tsconfig/extension.json` plus `@types/firefox-webext-browser`
  (`catalog:`); `ext-build` uses `base.json`. Packages with `.vue` use `vue-tsc` and
  `"typescript": "catalog:vue"` (see `packages/config/oxlint/README.md`).

## Rules

- `ext-platform/browser-global` (imported by `browser-error`) makes `browser` exist in Chrome;
  keep it in `sideEffects`.
- `BrowserIdentity` names the browser (`zen`, `chrome`, `edge`, `brave`; Arc and Helium read as
  Chrome). Pairing sends it as `&browser=` and the approve page registers a `zen` or `chromium` device.
- Only `ext-platform` touches `browser`, `chrome`, `fetch` and runtime globals; browser
  differences live only there. Features use platform services.
- A save and a tab report carry the tab's space from `SpaceOf`; never read workspaces or tab
  groups elsewhere.
- Background work runs on alarms, not `setInterval` (event pages get suspended).
- The API token comes from extension storage (options page; in Safari from the iPhone app). Never
  hardcode it or commit a SeeLater address: the build reads it from env (`build-origin`).

## Safari on iPhone

`apps/extension` builds for Safari (`build:safari`); `apps/ios` embeds it. Only tab sync runs
(`Live.layerSafari`).

- `ExtensionConfig.layerHostApp` asks the app on every `get` (`HostApp.request({ type:
  "stash/config" })`), stores nothing: `{ state: "signed-in", apiBaseUrl, deviceToken }` (the
  app's `ios` device token) or `{ state: "signed-out" }` (`Missing`). `set` fails with `Managed`;
  `clear` does nothing.
- Feature-detect missing APIs (tab groups, containers, some events) in `platform` only.
- The background page is not persistent: `Tabs.wakeOnTabChanges` registers listeners synchronously
  at the top of the entrypoint.

## Pages

Popup, options and "Save all & close" are `.vue` in their packages; app entrypoints only build the
runtime and mount them. A page shows state and calls its `actions` (effects on a `ManagedRuntime`).

- Options: pairing via `pair-extension.ts` (one-time code, `/connect/extension?code=…`,
  `pairings.claim`); one **Connect to SeeLater** button, another address behind "Use a different
  SeeLater", token by hand behind that. Connected: a segmented control sets View only or Control
  browser through `PATCH /devices/:id`. Disconnect asks first. No default browser controls: use
  the tactile classes of `look/src/tokens.css`.
- The popup pairs nothing: "Connect this browser" / "Reconnect" opens options, which starts pairing.
- A post on X (`link.post`) is a recent row in a post's order ("Media rows" in
  [docs/design.md](../../docs/design.md)); unreadable: `Post unavailable`. Remote pictures lazy,
  `referrerpolicy="no-referrer"`. Popup max height 600px; the recent list scrolls inside.
- A missing cover is the well (`well-cover.vue`, seeded by host), never a letter. The page card shows
  Saved / Done with Done and Reopen (`PATCH status`); the space picker sets the space on Save.
- Removing a link is a hard delete. The popup never focuses Undo or Remove, offers one-click Undo
  only for a link its own Save created (`created: true`), and asks before removing any other.
- `look/src/tokens.css` copies the web tokens (`packages/web/ui/src/styles.css`) by hand; never
  import `@seelater/web-*`. Popup and options import `@seelater/ext-look/tokens.css`.
- Logo is the Well mark ([docs/design.md](../../docs/design.md#logo)): `look/src/seelater-mark.svg`
  and `seelater-mark-sm.svg` copy the web kit's; `apps/extension/scripts/icons.ts` draws icons from them.

## Testing

`@effect/vitest` with the feature layer plus `@seelater/ext-platform/testing`; synthetic tabs and
URLs. One page test per page in happy-dom over fake `actions`: `popup/test/popup-page.test.ts`
(focus, deliberate remove, post row), `options/test/options-page.test.ts` (one button, confirm
before disconnect). `options/test/options-actions.test.ts` walks the pairing round trip.
