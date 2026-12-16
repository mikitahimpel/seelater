# @stash/extension

The Zen / Firefox extension, built with [WXT](https://wxt.dev). Rules: [CLAUDE.md](CLAUDE.md).

## Install

The web app serves `/downloads/stash-extension.xpi`; its Connect page links to it.

- Zen and release Firefox accept only Mozilla-signed add-ons. The deploy signs the `.xpi` as an
  unlisted AMO add-on when `WEB_EXT_API_KEY` and `WEB_EXT_API_SECRET` (`AMO` item, `Stash` vault,
  see `.env.example`) are in env.
- Unsigned: only Developer Edition or Nightly with `xpinstall.signatures.required=false`; in Zen
  use `about:debugging` → "This Firefox" → "Load Temporary Add-on…".
- `package:xpi` writes `stash-extension.json` (`{ "signed": true|false }`) beside the `.xpi`.

## Build

```sh
pnpm --filter @stash/extension build                       # .output/stash-<version>-firefox.zip
pnpm --filter @stash/extension package:xpi -- <out.xpi>    # what the deploy runs
pnpm --filter @stash/extension build:safari                # .output/safari-mv2/, for apps/ios
STASH_WEB_ORIGIN=http://localhost:8791 pnpm --filter @stash/extension build   # one-button connect
pnpm --filter @stash/extension dev                         # .output/firefox-mv2-dev/, 0.0.0.0:3000
```

- The deploy sets `STASH_WEB_ORIGIN`; without it the options page asks for the address.
- Firefox builds as MV2. A signed build gets a dated version (`1.<YYYYMMDD>.<minute>`, AMO signs
  each version once); signed files are cached in `.output/signed/` by build hash.
- The Safari build only reports open tabs; its device token comes from the iPhone app over native
  messaging ([apps/ios/README.md](../ios/README.md)).
- Where `web-ext` cannot start a browser (WSL, remote host), load
  `.output/firefox-mv2-dev/manifest.json` at `about:debugging`.

## Setup and use

Installing opens the options page (later `about:addons` → Stash → Preferences).

- **Connect to Stash** opens a Stash tab; both pages show a four-character check code. Approving
  registers a Zen device (`POST /pairings`); the options page claims the token
  (`POST /pairings/claim`, polled every 2 s for up to 15 min).
- **Use a different Stash** takes another address; **Enter a device token by hand** takes
  `https://<stash>/api` and a token, checked with `GET /auth/me`.
- With a token the background polls `GET /devices/:id/commands?status=pending` every minute and on
  start, runs each command (`close-tab`) and acks it `done` or `failed`.
- Popup: toolbar button or <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>A</kbd>. **Save** (<kbd>Enter</kbd>),
  then **Saved** with **Undo**; a page already in Stash (`GET /links?url=…`) shows **Remove**. It
  polls the link every 2 s, up to 40 times, for tags and preview. **Search Stash** opens
  `<stash>/search?q=…`; **Recent** lists the last 5 saved links.
- Hotkeys (change at `about:addons` → ⚙ → "Manage Extension Shortcuts"):
  - <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>S</kbd> saves the current tab. Badge: `✓` saved, `wait`
    rate limited, `off` API unreachable, `!` not saved. Rate-limited, offline and pre-token saves
    queue in extension storage and retry.
  - <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>W</kbd> saves every tab of the window (in Zen, the current
    workspace) and closes them after a confirmation page. Pinned and non-http(s) tabs are skipped.
    Tabs go through `POST /links/batch`; only tabs whose links come back saved are closed, so
    pressing again retries the rest. If no tab would remain, a blank one opens.
- Screenshots: `pnpm --filter @stash/extension screenshots` and `screenshots:options`
  (`docs/screenshots/extension-*`).
