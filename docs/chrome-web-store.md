# Chrome Web Store

CI builds `seelater-<version>-chrome.zip` on every push to main (artifact `seelater-chrome-extension`
of the CI run). Nothing uploads it for you.

## Build

- Set the repository variable `SEELATER_WEB_ORIGIN` to the app's origin. The zip bakes it in and
  limits `host_permissions` to it; without it the extension asks for all http(s) sites.
- Locally: `STASH_WEB_ORIGIN=<origin> pnpm --filter @seelater/extension build:chrome`.
- The store wants a higher `version` for every upload: bump `apps/extension/package.json`.

## What the owner does

1. Register a developer account at the Chrome Web Store dashboard (one-time fee).
2. New item → upload the zip. The item ID is assigned then.
3. Store listing: name SeeLater, summary from the manifest description, category Productivity,
   icon `128.png`, screenshots 1280x800 (up to 5), small promo tile 440x280.
4. Privacy tab:
   - Single purpose: save links and report open tabs to the user's own SeeLater.
   - Permissions: `tabs` (read the URL and title of the page to save and of open tabs),
     `tabGroups` (spaces), `storage` (device token), `alarms` (background sync),
     host permission for the SeeLater origin (the api).
   - Data: web history (tab URLs and titles) and website content (page title); sent only to the
     user's SeeLater, never sold or used for ads. Add a privacy policy URL.
   - No remote code.
5. Submit for review. Broad `host_permissions` (a build without the origin) slow review.

## Stable ID

Pairing and the api use a device token, not cookies or an OAuth redirect, so the extension ID
never has to be known. If one is needed later (for example `externally_connectable`), the first
upload fixes it; to get one before that, generate a key pair, put the public key in the manifest
`key`, and keep the private key in Proton Pass (`SeeLater` vault). Never commit it.

## Screenshots

Real captures of the unpacked build (built with `STASH_WEB_ORIGIN=https://app.seelater.link`) against
`pnpm dev:api` started with `STASH_WEB_ORIGIN` and `SEELATER_MCP_ORIGIN` set to that origin. Chrome for
Testing reaches it through `--host-resolver-rules` and a local TLS proxy, so the popup and options show
the production address. Chrome 137+ ignores `--load-extension`: use Chrome for Testing.
