# mac-agent

Reads open iPhone Safari tabs from the iCloud Tabs database and posts them to the SeeLater API. It
watches the database directory (FSEvents), posts about 2 s after writes settle, and polls every
15 minutes as a fallback. Runs at login as a launchd user agent.

## Install from the web app (no checkout)

The Connect page (Mac → Safari tabs) creates the device and token and shows the command:

```sh
curl -fsSL 'https://<seelater>/downloads/install-mac-agent.sh' | STASH_URL='https://<seelater>' STASH_DEVICE_TOKEN='<token>' bash
curl -fsSL 'https://<seelater>/downloads/install-mac-agent.sh' | bash -s -- --uninstall
```

Without `STASH_DEVICE_TOKEN=…` it asks for the token. Needs Node 24+. It downloads the bundle to
`~/Library/Application Support/stash-mac-agent/`, writes a launchd plist (token inside, mode 600),
starts it and prints the Node binary to give Full Disk Access.

## Install from a checkout

Needs macOS with iCloud Safari tab sync, the dev shell and a logged-in `pp`.

1. `pnpm install`
2. Create the gitignored `apps/mac-agent/.env` (a URL and a `pass://` reference, never the token):

   ```sh
   STASH_API_URL=https://seelater.example.com
   STASH_DEVICE_TOKEN=pass://<vault>/<item>/<field>
   # Optional: STASH_POLL_INTERVAL=15 minutes, STASH_CLOUD_TABS_DB=<path>, STASH_STATE_FILE=<path>
   ```

3. `apps/mac-agent/install.sh` renders the plist into `~/Library/LaunchAgents`, bootstraps it and
   prints the binaries needing Full Disk Access. Run again after moving the repo or changing Node
   or the env file. `--print` shows the plist only.

Overrides: `NODE_BIN`, `PP_BIN`, `STASH_AGENT_ENV_FILE`, `STASH_AGENT_LOG_DIR`, `LAUNCH_AGENTS_DIR`.

## Full Disk Access, logs, uninstall

- System Settings → Privacy & Security → Full Disk Access: add each path `install.sh` printed (the
  real `pp` and `node`), then `launchctl kickstart -k gui/$(id -u)/com.stash.mac-agent`. After a
  Node upgrade grant the new binary and run `install.sh` again.
- Logs: `~/Library/Logs/stash-mac-agent/mac-agent.log` and `mac-agent.err.log` (never the token).
  State: `launchctl print gui/$(id -u)/com.stash.mac-agent`.
- `apps/mac-agent/uninstall.sh` removes the plist; logs and
  `~/Library/Application Support/stash-mac-agent/state.json` stay.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Operation not permitted` opening `CloudTabs.db` | Full Disk Access missing for `pp` or `node`. |
| `CloudTabs.db` not found | Turn on Safari in System Settings → Apple Account → iCloud, open Safari once. |
| No tabs from the iPhone | Turn on Safari in the iPhone's iCloud settings, wait for a sync. |
| `pp` errors in `mac-agent.err.log` | `pp` logged out or wrong reference. |
| Config error naming `STASH_API_URL` or `STASH_DEVICE_TOKEN` | Missing in the env file, or `STASH_AGENT_ENV_FILE` is wrong. |
| `401` from the API | Token revoked or wrong: create a new one. |
| `Bootstrap failed: 5` | `uninstall.sh`, then `install.sh`; check with `plutil -lint`. |
| Restart loop | Read `mac-agent.err.log`; launchd restarts at most once a minute. |
