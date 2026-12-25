# SeeLater: architecture

Links and open tabs from every device in one searchable, AI-organized store, also reachable from
Claude through MCP.

## Clients

| Client | Does |
|---|---|
| Zen / Firefox / Chrome extension | Popup saves the page (Undo), opens SeeLater and search, lists latest saves. Hotkey saves the tab; "Save all & close" saves a window or workspace. Saves and tab reports carry the tab's [space](#spaces). Reports open tabs on change (debounced 1.5 s, private windows excluded), runs remote commands when [mode](#device-mode) allows. Options page switches mode. Popup says Not connected on a rejected token, with Reconnect. |
| iPhone | `apps/ios` ([native.md](native.md)): web passkey sign-in, `ios` device, token in shared Keychain. Share extension and App Intent queue links in the App Group, upload via background `URLSession`. Safari Web Extension reports open tabs. Inbox, search, Open now, Today (`packages/ios/{links,open-tabs,digest}`), live through `GET /events` plus catch-up. Link screen edits title and tags, sends to a control-mode browser (`open-url`). Apple Shortcut POST is a fallback. `mac-agent` reads iPhone tabs from Safari's iCloud Tabs database on a Mac. |
| Web app | Header field (⌘K): text filters the Inbox (semantic + keyword); one URL is looked up with `GET /links?url=` and shown or offered as save. `/save` page. Inbox (New, Seen, Done), tag/type/space filters. Open now: all devices' tabs, [silent devices](#silent-devices) under a banner. Settings `/settings/<section>`: Account, Devices & connections, Members (owner), Developer (API tokens). |
| Claude (MCP) | Remote MCP connector. Link tools filter by space; `list_spaces`; `list_open_tabs` gives each device's mode; acting on a view-only device is refused (`close_tab_on_device` answers Conflict, `archive_tab` only saves). |
| Cron | Marks Zen tabs older than N days done on control-mode, non-silent devices. Weekly digest. Hourly: re-queues links awaiting enrichment, backfills image and author. |

## Runtime topology

```
Zen extension ─┐  API token
iOS Shortcut ──┤  API token
mac-agent ─────┤  API token          ┌─ D1 (links, tags, devices, open_tabs, commands, api_tokens, FTS5)
web (SPA) ─────┤  passkey/Google ► apps/api (Worker, Effect HttpApi) ─┼─ Vectorize (embeddings)
               │                     ▲    │                          ├─ R2 (page text, transcripts)
Claude ──OAuth──► apps/mcp (Worker) ─┘    └─ Queue ─► enrichment consumer
                    Service Binding               fetch text / transcript → Claude (tags, summary, type) → embedding
```

- `apps/api` owns all data. `apps/mcp` calls it through a Service Binding with the typed
  `HttpApiClient` from `packages/contracts/api`.
- `apps/web` is a static Vue SPA on Workers Static Assets; its Worker serves the api under `/api`
  and, on a custom domain, MCP under `/mcp`, through Service Bindings.
- **Live updates.** One WebSocket to `GET /events` per client, one `LinkEvents` Durable Object per
  user (hibernating). Events: `link.updated` (whole link), `link.deleted` (id), `tabs.updated`,
  `device.updated`. Writers post after the write, fire-and-forget with a timeout. No replay: after
  a gap clients call `GET /links?updatedSince=<time>` (`links.updated_at`, set by triggers) and
  `GET /tabs`; without a stream, `GET /links?ids=…` for pending links.
- Save answers at once and enqueues enrichment: Enricher → Classifier → Embedder, writing D1,
  Vectorize, R2. Retries and timeouts use Effect `Schedule`.
  - YouTube: title and channel (author) from oEmbed, thumbnail from the video id, transcript best
    effort.
  - A link with no text gets no summary.
  - A post on X (x.com, twitter.com, mobile and fx/vx hosts) is stored as
    `https://x.com/<handle>/status/<id>`, read from `cdn.syndication.twimg.com/tweet-result` with
    `publish.twitter.com/oembed` as fallback; x.com HTML is never fetched. Stored in `post`, named
    "<Name>: <first line>"; a short post is its own summary. Unreadable: stored as unavailable.

## Stack

| Concern | Choice |
|---|---|
| Language | TypeScript, Effect v4 (see CLAUDE.md) |
| Infra | Alchemy (`alchemy@2.0.0-beta.x`, pinned exact) |
| Platform | Workers, D1, Vectorize, Queues, R2, KV, Cron, Service Bindings, Static Assets |
| AI | Claude via `@effect/ai` Anthropic (`claude-haiku-5-5`); embeddings Workers AI `@cf/baai/bge-m3` |
| Web | Vue 3, Vite, vue-router, Tailwind + shadcn-vue, `@effect/atom-vue`, `HttpApiClient` |
| Extension | WXT (Firefox/Zen first, Chrome MV3) |
| mac-agent | Node + Effect, reads `~/Library/Containers/com.apple.Safari/Data/Library/Safari/CloudTabs.db` (Full Disk Access), launchd |
| Monorepo | pnpm workspaces + catalogs, Turborepo |
| Lint / format / test | oxlint, oxfmt, `vue-tsc`; Vitest (Effect Layers) |

## Layout

Repo map and isolation table: root `CLAUDE.md`. Contracts:
`packages/contracts/{domain,api}` (Effect Schema; HttpApi). Backend:
`links enrichment search tabs auth digest users server platform testing`.

### Tests in apps

`pnpm check:app-tests` (`packages/config/app-tests`) runs before every `test`.

- **Where**: `apps/<app>/smoke/` or `apps/<app>/e2e/` only; the app's Vitest config includes
  nothing else. Any other `*.test.*` / `*.spec.*` in `apps/` fails.
- **Only entries**: these files import only the app's entries (loaded directly by a runtime, build
  tool or deploy: `src/worker.ts`, `src/main.ts`, `entrypoints/**`, `wxt.config.ts`,
  `vite.config.ts`), listed in `packages/config/app-tests/src/app-entries.ts`. Type imports are ok.
- **`smoke/`**: the app in the test process (an entry, or the app's own files by name: migrations,
  icons, `index.html`, `styles.css`).
- **`e2e/`**: the app as its own process (`node:child_process`: `alchemy dev`, `node src/main.ts`,
  `install.sh`; or Playwright).
- **Swift (`apps/ios`)**: only XCUITests in `apps/ios/e2e/`, no `@testable import`. Unit tests in
  `packages/ios/<package>/Tests` (`swift test`).

### OpenAPI spec

Effect Schema in `packages/contracts` is the source. `packages/contracts/api/openapi.json` (OpenAPI
3.1 of `SeeLaterApi`) is committed for non-TypeScript clients.

- `pnpm --filter @seelater/contracts-api openapi` rewrites it; `test/openapi.test.ts` fails when stale.
  oxfmt skips it.
- Every exported schema has an `identifier`. Transformation schemas (`Timestamp`, `LinkStatusInput`,
  `SpaceName`, errors) set it with `Schema.annotateEncoded`; names ending in `Encoded` fail a test.
- Brands are lost: an ID is a string component named `…Id`.
- Time fields use `Timestamp` (`@seelater/contracts-domain/timestamp`, ISO 8601); effect@4.0.6 drops
  `format: "date-time"`, so the name marks dates.
- Unions of structs are `anyOf` without discriminator; each member has a one-value `type`, `kind`,
  `state` or `_tag` enum.
- `LinkEvent` (the `GET /events` socket) is added by an `OpenApi.Transform` on `SeeLaterApi`
  (`api/src/link-event-component.ts`).

### Swift client

The generator reads `openapi.json`, never the TypeScript schemas.

```
packages/contracts/api/openapi.json   committed; CI fails when stale
        │  packages/contracts/swift-gen (run by apps/codegen: `pnpm codegen`)
        ▼
packages/ios/api                      Package.swift and hand-written code committed;
                                      Sources/SeeLaterAPI/Generated and Tests/…/Generated gitignored
```

- Run `pnpm codegen` before every Swift build and test (`swift test --package-path packages/ios/api`).
- Generator tests (Vitest): snapshot of Swift for a fixture spec
  (`packages/contracts/swift-gen/test/snapshots/fixture/`); the real spec must generate; an
  unmapped schema fails (`UnsupportedSchema`).
- Conformance fixtures: `@seelater/contracts-api/conformance-fixtures` (synthetic wire values) are
  written to `Tests/SeeLaterAPITests/Generated/fixtures.json`; Swift decodes and re-encodes each.
- Client: hand-written `SeeLaterClient(baseURL:token:)` plus one generated client per `HttpApi` group
  (`seelater.links.get(id:)`; an endpoint named like its group is `callAsFunction`). `GET /events` is
  `seelater.events()`; Google redirects are not generated.

| Schema | Swift |
|---|---|
| `Struct` | `struct …: Codable, Sendable, Hashable`, public memberwise `init` |
| union of literals | `enum …: String, Codable, CaseIterable` |
| union of structs | `enum` with associated values, decoded by the one-value enum |
| `Timestamp` | `Date` (ISO 8601, ms) |
| `…Id` string | `struct …ID: RawRepresentable, Codable, Hashable` |
| other named strings, numbers | `typealias` |
| object without properties | `JSONValue` |
| `NullOr(x)`, optional key | `x?`; required nullable key encodes `null` |
| endpoint | `async throws(…Error)` on a group client |
| endpoint errors | one `enum` per endpoint, plus `unexpected(SeeLaterFailure)` |

## Platform packages

Only a context's `platform` package touches runtime globals (rule in CLAUDE.md).

- `packages/web/platform`: Web APIs over `@effect/platform-browser`, plus `share`, `network`,
  `visibility`, `theme`, `keyboard`, `live-socket`, `recent-searches`. `./testing`: in-memory layers.
- `packages/extension/platform`: `browser.*`; `layerSafari` takes config from the iPhone app
  (`HostApp`, native messaging).
- `packages/backend/platform`: Cloudflare bindings (D1, Queue, Vectorize, R2, KV, AI, `LinkEvents`)
  as Effect services.
- `packages/mcp/platform`: the Service Binding to the api as a typed client.

## Auth

- **Web** sign-in: passkeys and Google; a user may have several (Settings → Account; never unlink
  the last).
  - **Passkeys** (`@simplewebauthn/server`): discoverable, RP id = host of `WEB_ORIGIN`, user
    verification required. Challenges in D1 `passkey_challenges`, 5 minutes, taken once with
    `DELETE … RETURNING`; `passkeys` keeps public key, counter, sync flag.
  - **Google**: OIDC code flow with PKCE, `state`, `nonce` (`/api/auth/google/start` → callback),
    bound by an HttpOnly cookie; flow in D1 `google_flows`, taken once. ID token checked: RS256 via
    JWKS (cached by `max-age`, at most 1 h), `iss`, `aud`, `azp`, `exp`, `nonce`. Account matched by
    `sub`. `GOOGLE_CLIENT_ID` (var) and `GOOGLE_CLIENT_SECRET` (secret) enable it; without them the
    button is hidden and routes answer 503.
  - No account without an [invite](#users), except the owner: while the owner has no way in, the
    first Google sign-in with a verified `OWNER_EMAIL` becomes the owner's Google account.
  - Sessions: HttpOnly, Secure, SameSite=Lax cookies. Writes are JSON (cross-site forms need a CORS
    preflight only `WEB_ORIGIN` passes). Open sign-in endpoints are rate limited per IP.
- **MCP**: OAuth 2.1 via `@cloudflare/workers-oauth-provider` (state in KV). On the custom domain
  `/authorize` goes through the web login (`/login?redirect=/authorize/session?state=…`) and mints
  the grant's token for the session user (`POST /internal/mcp-tokens/session`; revokes itself if the
  upstream transaction fails). Elsewhere `/authorize` answers 503; earlier grants keep working.
  The token `Claude (MCP)` comes from the api's binding-only `InternalApi`, lives in the encrypted
  grant props; revoking it (Settings → Developer) forces a new sign-in.
- **iPhone**: passkey of the web app (allowed by `/.well-known/apple-app-site-association`, served
  from `APPLE_TEAM_ID`, 404 without) opens a web session in an ephemeral `URLSession`; the app calls
  `POST /devices` (`kind: "ios"`), `POST /tokens`, `POST /auth/logout`, then uses the device token.
- **Extension, Shortcut, iPhone, mac-agent**: per-device API tokens, hashes only, individually
  revocable.
- Every endpoint requires auth except sign-in ceremonies, the pairing claim and
  `POST /invites/check`. Saving is rate limited per user.

## Users

One **owner**, any number of invited **members**. Every row of user data belongs to one user; no
request, queue message, cron run, search or event reads or changes another's.

- `users`: id, display name, role (`owner` / `member`), daily AI quota, created at. The owner has
  the fixed id `owner` (migration). `user_identities` maps a provider account (Google `sub`) to a
  user; `passkeys` holds passkeys.
- **Scoping**: `devices`, `links`, `link_tags`, `open_tabs`, `commands`, `sessions`,
  `device_pairings`, `api_tokens`, `digests` have required `user_id` (cascading FK). `tags` are
  shared names; the link-tag mapping is per user. One link per canonical URL per user. `links_fts`
  has `user_id`; every Vectorize vector has indexed `userId` metadata that every query filters on;
  D1 has the last word.
- **`CurrentUser`**: `Authorization` provides `CurrentUser { id, role }`. Every repo method
  requires it and puts `user_id = ?` in its SQL, so a query without a user does not typecheck.
  Layers never capture a user (`ServiceContext.capture`). The queue consumer takes the user from the
  message's link; each cron job runs once per user. Another user's id answers 404.
- **Live stream**: `LinkEvents` Durable Object named `user:<id>`, never caller-chosen; the Worker
  asks the api who the caller is before the upgrade.
- **Invites**: owner creates in Settings → Members; single use, 7 days, revocable, hash only.
  `/invite/<token>` is the login page; first sign-in creates the member. Members cannot invite.
- **Removing a member** (owner, confirmed): delete sessions and tokens, then vectors, R2 texts and
  rows, close the stream object and clear its storage. Safe to repeat.
- **AI quota**: a member has `daily_ai_quota` enrichments per UTC day (default 200; owner
  uncapped). Over the cap a link stays pending; the hourly requeue retries next day.
- **Test**: `packages/backend/server/test/user-isolation.test.ts` reads endpoints from `SeeLaterApi`
  and calls each as one user against another's data; an endpoint without a case fails.

## Spaces

A space is the browser's grouping of tabs: Zen workspace, else tab group (`browser.tabGroups`),
else container (`browser.contextualIdentities`), else none. The extension's `SpaceOf` resolves it.

In Firefox any container counts as a space, not only a Zen workspace's default one. In control
mode a link opens in a tab group of the space's name ([Device mode](#device-mode)).

Zen:

- Extensions cannot read a tab's workspace. Zen's tab groups are its **folders**: a tab in a folder
  has the folder's name.
- A tab in no folder takes its container's name (`contextualIdentities.get(cookieStoreId)`); a
  workspace with a default container opens tabs there. Container colors map to the tab-group
  palette (turquoise is cyan; `toolbar` is no color).
- `tabs.query` returns only the visible workspace's tabs (zen-browser/desktop#11210), so a report
  covers that workspace.

Model:

- `Space` (`@seelater/contracts-domain/space`) is `{ name, color? }`: name trimmed, at most 200 chars;
  color from the tab-group palette. Names equal ignoring case are one space (`space_key`).
- A link keeps the space of its last save that had one. Not editable.
- `GET /links?space=`, `GET /search?space=`; `GET /spaces` lists spaces with link counts (done
  included), most links first, named as on the latest changed link. Open now groups by space when
  present, else window.

## Device mode

`Device.mode`:

- **`view`** (default): reports tabs and spaces; SeeLater changes nothing. `POST
  /devices/:id/commands` answers 409 `Conflict`; Done only saves (`POST /tabs/archive` answers
  `command: null`); auto-done skips the device; the extension acks `failed` on a stray command.
- **`control`**: Close on device and Done close the tab; iPhone "Open on <device>" sends `open-url`
  with the space. The popup and that command open a link in its space: tab group of that name in
  the current window, created with the space's color (`OpenInSpace` in
  `@seelater/ext-platform/browser-spaces`; Zen workspaces are their folder group).
- Only a `zen` device takes commands (`takesCommands` in `@seelater/backend-tabs`, `controlled` in
  Open now); a Mac agent in `control` is refused like view. Devices from before migration 0029 are
  `control`.
- `PATCH /devices/:id` `{ mode }`: signed-in user for any own device (Settings → Devices &
  connections; iPhone and Mac agent have no switch), a device token for itself only. Another user's
  device is 404. The api sends `device.updated`; the extension reads its mode on every command poll
  (1/min) and stores it.

## Silent devices

A browser that stops reporting must not pass its last snapshot off as live.

- Rule in `device-silence.ts` (`@seelater/backend-tabs`): a device is in touch when its token is used
  (written at most 1/min), it saves or reports tabs; latest is `lastSeenAt`. Heartbeat is tab-sync's
  5-minute alarm. A `zen` device that has reported tabs and has been out of touch over 3 heartbeats
  (15 min) is **silent**. iPhone and Mac agent are never silent.
- `GET /tabs` gives each device `lastSeenAt` and `silent`; `tabs.updated` clears it client-side.
- Open now keeps the tabs under a banner with Reconnect; never Stale; Done and Close off; Save
  works; auto-done skips it.
- Settings → Devices shows "Not reporting since <date>" with Reconnect and Remove
  (`DELETE /devices/:id`, signed-in user only: removes device, tokens, open tabs, commands; saved
  links stay).
- The popup says Not connected when the api rejects its token, with Reconnect (options page,
  pairing started).

## Data model

- `links`: id, url, canonical_url, title, status (`new` → `seen` when opened → `done`; old
  `archived` maps to `done`), type (`article` / `video` / `tool` / `repo` / `other`), summary,
  language, image_url (remote, never proxied or stored), author (channel, page author, or post
  `@handle`), post (JSON of `Link.LinkPost` or the unavailable marker), source_device_id,
  created_at, updated_at (triggers; `updatedSince`), enriched_at, enrichment_error,
  enrichment_attempts (hourly requeues, capped), space / space_key / space_color, metadata_version
  (image/author version; hourly cron backfills older links once)
- `tags`, `link_tags`
- `devices`: id, name, kind (`zen` / `ios` / `mac-agent`), mode, tabs_taken_at,
  tabs_window_start / tabs_window_count (per-device report limit)
- `open_tabs`: device_id, url, title, opened_at, last_seen_at, last_active_at, window_id,
  window_name, space_name, space_color, favicon_url (replaced per snapshot)
- `commands`: id, device_id, kind (`close-tab`, `open-url`, …), payload, status
- `api_tokens`: id, user_id, device_id (null for a user token), name (user tokens), hash,
  created_at, revoked_at
- `users`, `user_identities`, `invites` (token hash, expires_at, revoked_at, accepted_at /
  accepted_by), `ai_usage` (enrichments per user and UTC day); all tables but `tags` have `user_id`
- FTS5 over title / summary / text with `user_id`; Vectorize embeddings keyed by link id with
  `userId`; full text and transcripts in R2.

Public repo hygiene and secrets: root `CLAUDE.md`. Stage `prod` serves web, api and MCP on one
hostname ([deploy.md](deploy.md#custom-domain)); other stages use `*.workers.dev`.
