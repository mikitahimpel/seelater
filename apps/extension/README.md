# @stash/extension

The Zen / Firefox extension, built with [WXT](https://wxt.dev). Rules: [CLAUDE.md](CLAUDE.md).

## Install

The web app serves `/downloads/stash-extension.xpi`; its **Connect** page links to it.

- Zen and release Firefox accept only Mozilla-signed add-ons. The deploy signs the `.xpi` as an
  unlisted AMO add-on when `WEB_EXT_API_KEY` and `WEB_EXT_API_SECRET` (`AMO` item, `Stash` vault, see
  `.env.example`) are in env.
- Unsigned `.xpi`: installs only in Developer Edition or Nightly with
  `xpinstall.signatures.required=false`. In Zen load it at `about:debugging` → "This Firefox" →
  "Load Temporary Add-on…".
- `package:xpi` writes `stash-extension.json` (`{ "signed": true|false }`) beside the `.xpi`; the
  Connect page reads it.

## Build

```sh
pnpm --filter @stash/extension build                       # .output/stash-<version>-firefox.zip
pnpm --filter @stash/extension package:xpi -- <out.xpi>    # what the deploy runs
pnpm --filter @stash/extension build:safari                # .output/safari-mv2/, for apps/ios
STASH_WEB_ORIGIN=http://localhost:8791 pnpm --filter @stash/extension build   # one-button connect
```

- The deploy sets `STASH_WEB_ORIGIN`; without it the build has no built-in Stash and the options
  page asks for the address.
- Firefox builds as MV2 into `.output/firefox-mv2/`. A signed build gets a dated version
  (`1.<YYYYMMDD>.<minute>`, AMO signs each version once); signed files are cached in
  `.output/signed/` by build hash.
- The Safari build only reports open tabs and gets its device token from the iPhone app over
  native messaging ([apps/ios/README.md](../ios/README.md)).

## Develop

```sh
pnpm --filter @stash/extension dev
```

Builds `.output/firefox-mv2-dev/` and serves on `0.0.0.0:3000`. Where `web-ext` cannot start a
browser (WSL, remote host), load `.output/firefox-mv2-dev/manifest.json` at `about:debugging`.

## Setup

Installing opens the options page (later: `about:addons` → Stash → Preferences).

| Not connected | Waiting for approval | Connected | Stash unreachable |
|---|---|---|---|
| <img src="../../docs/screenshots/extension-options-unpaired-light.png" width="220"> | <img src="../../docs/screenshots/extension-options-pairing-light.png" width="220"> | <img src="../../docs/screenshots/extension-options-paired-light.png" width="220"> | <img src="../../docs/screenshots/extension-options-error-light.png" width="220"> |
| <img src="../../docs/screenshots/extension-options-unpaired-dark.png" width="220"> | <img src="../../docs/screenshots/extension-options-pairing-dark.png" width="220"> | <img src="../../docs/screenshots/extension-options-paired-dark.png" width="220"> | <img src="../../docs/screenshots/extension-options-error-dark.png" width="220"> |

- **Connect to Stash** opens a Stash tab; both pages show the same four-character check code.
  Approving registers a Zen device (`POST /pairings`); the options page claims the token
  (`POST /pairings/claim`, polled every 2 s for up to 15 min).
- Connected: shows the Stash and device, last saved page (`GET /devices/activity`), last tab sync,
  **Open Stash**, **Sync tabs now**, **Disconnect** (asks first; the device stays listed in Stash).
- **Use a different Stash** takes another address; **Enter a device token by hand** takes
  `https://<stash>/api` and a token, checked with `GET /auth/me` (old settings kept on rejection).
- With a token, the background polls `GET /devices/:id/commands?status=pending` every minute and on
  start, runs each command (`close-tab`) and acks it `done` or `failed`.
- `pnpm --filter @stash/extension screenshots:options` retakes the pictures (`preview/options/`).

## Use

Toolbar button or <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>A</kbd> opens the popup.

| Not connected | Connected | Saved |
|---|---|---|
| <img src="../../docs/screenshots/extension-popup-not-paired-light.png" width="380"> | <img src="../../docs/screenshots/extension-popup-paired-light.png" width="380"> | <img src="../../docs/screenshots/extension-popup-saved-light.png" width="380"> |
| <img src="../../docs/screenshots/extension-popup-not-paired-dark.png" width="380"> | <img src="../../docs/screenshots/extension-popup-paired-dark.png" width="380"> | <img src="../../docs/screenshots/extension-popup-saved-dark.png" width="380"> |

- **Save** (<kbd>Enter</kbd>) then **Saved** with **Undo** (deletes the link just created). A page
  already in Stash (`GET /links?url=…`) shows **Saved** and **Remove** (asks first). The popup polls
  the link every 2 s, up to 40 times, and shows tags and preview when enrichment is done.
- **Search Stash**: <kbd>Enter</kbd> opens `<stash>/search?q=…`. **Open Stash** switches to or opens
  a Stash tab.
- **Recent**: last 5 saved links.
- `pnpm --filter @stash/extension screenshots` retakes the pictures (`preview/popup/`).

Hotkeys (change at `about:addons` → ⚙ → "Manage Extension Shortcuts"):

- <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>S</kbd> saves the current tab. The badge shows `✓` saved,
  `wait` rate limited, `off` API unreachable, `!` not saved. Rate-limited, offline and pre-token
  saves are queued in extension storage and retried.
- <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>W</kbd> saves every tab of the window (in Zen, the current
  workspace) and closes them after a confirmation page. Pinned and non-http(s) tabs are skipped.
  Tabs go through `POST /links/batch`; only tabs whose links come back saved are closed, so pressing
  again retries the rest. If no tab would remain, a blank one is opened.
