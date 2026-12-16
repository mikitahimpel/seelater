# Stash: architecture

Stash collects links and open tabs from every device into one searchable, AI-organized store. A
save is one action; AI tags and summarizes every link; search works by meaning; the same data is
reachable from Claude through MCP.

## Product surface

| Client | What it does |
|---|---|
| Zen / Firefox extension | Popup saves the current page (shows saved, with Undo), opens Stash and its search, lists the latest saves. Hotkey saves the current tab. "Save all & close" saves a window or workspace. Every save and tab report carries the tab's [space](#spaces). Reports open tabs on every tab change (debounced 1.5 s, only when changed, private windows left out) and executes remote commands (e.g. close a tab) when its [mode](#device-mode) allows. Options page switches the mode. The popup says Not connected when its token is rejected, with a one-click Reconnect. |
| iPhone | Native app (`apps/ios`, see [native.md](native.md)): signs in with the web app's passkey, registers an `ios` device, keeps its token in the shared Keychain. Share extension and the "Save to Stash" App Intent queue links in the App Group and upload with a background `URLSession`. Safari Web Extension (tab sync only) reports the phone's open tabs as that device, with the token it asks the app for over native messaging. Inbox (New, Done), search and Open now (`packages/ios/{links,open-tabs}`), kept current in the foreground by `GET /events` and catch-up; Done, Delete with Undo, on a tab Done and Save. A link screen shows summary, space, tags, source, opens in-app Safari or Safari, edits title and tags, and sends to a control-mode browser ("Open on <device>", an `open-url` command). Inbox filters by space. Opens on **Today** (`packages/ios/digest`): three picks from `GET /digest/latest` and the Inbox, optional local evening reminder, "Next to read" widget (both read a snapshot the app writes into the App Group). An Apple Shortcut in the share sheet POSTs a link to the API as fallback. `mac-agent` reads open iPhone tabs on a Mac from Safari's iCloud Tabs database (FSEvents, slow poll fallback). |
| Web app | One header field (⌘K): text filters the Inbox in place (semantic + keyword, by type, device, date); one URL alone is looked up with `GET /links?url=` (canonical URL): a saved link shows alone, a new one is offered as "Save <site/path>" (↵ saves, idempotent, pending row). `/save` page (Shortcut, extension). Tag, type, space filters; Inbox (not done) with New, Seen, Done filters; one Done action with Undo (opening makes a link seen). "Open now": tabs of all devices grouped by device, then space, else window, live; silent devices under a banner ([Silent devices](#silent-devices)); actions save, copy link, open, done (save and close), close on device (view-only device: Done only saves); bulk save. Settings from the account menu, one address per section (`/settings/<section>`): Account, Devices & connections (guides, devices with [mode](#device-mode)), Members (owner), Developer (API tokens). Installable to the iPhone home screen. |
| Claude (MCP) | Remote MCP server as a custom connector (claude.ai, desktop, iOS, Claude Code). Link tools filter by space; `list_spaces`. `list_open_tabs` gives each device's mode; acting on a view-only device is refused (`close_tab_on_device` answers Conflict, `archive_tab` only saves). |
| Cron | Marks Zen tabs older than N days done (saved as done links, closed through the extension) on control-mode, non-[silent](#silent-devices) devices only. Weekly digest. Hourly: re-queues links awaiting enrichment, backfills preview image and author of older links. |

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

- `apps/api` is the only owner of data. `apps/mcp` calls it through a **Service Binding** with the
  typed `HttpApiClient` from `packages/contracts/api`: just another client.
- `apps/web` is a static Vue SPA on Workers Static Assets. Its Worker serves the api same-origin
  under `/api` and, on a custom domain, MCP under `/mcp`, both through Service Bindings.
- **Live updates.** A signed-in client holds one WebSocket to `GET /events` and gets a `LinkEvent`
  (`link.updated` with the whole link, `link.deleted` with its id) for every change of the user's
  links (save from any client, batches in one call of at most 100, enrichment result, metadata
  backfill, status change, delete), `tabs.updated` (a device's new tab set and which tabs are saved)
  after every tabs report, and `device.updated` after a mode change. One `LinkEvents` Durable Object
  per user holds the streams (hibernating WebSockets). The Worker authenticates the upgrade and
  hands the socket over; writers post the event after the write, fire-and-forget with a timeout, so
  a broken stream never fails a write. The stream replays nothing: after a gap a client asks
  `GET /links?updatedSince=<last event time>` (`links.updated_at`, kept by triggers) and `GET /tabs`;
  a client without a stream asks only for pending links with `GET /links?ids=…`. The web app lays
  events over cached answers in place; the extension popup uses the `ids` call.
- Saving answers at once and enqueues enrichment. The consumer runs Enricher → Classifier →
  Embedder and writes D1, Vectorize and R2. Retries and timeouts use Effect `Schedule`.
  - YouTube: title and channel (stored as author) from oEmbed, thumbnail from the video id; the
    watch page (transcript) is best effort (YouTube often answers Workers with a consent page).
  - A link with no text gets no summary.
  - A post on X (`x.com`, `twitter.com`, mobile hosts, `fxtwitter` / `vxtwitter`, …) is stored
    under `https://x.com/<handle>/status/<id>`, read from `cdn.syndication.twimg.com/tweet-result`
    with `publish.twitter.com/oembed` as fallback; x.com's HTML is never fetched. It is stored on
    the link (`post`), named "<Name>: <first line>"; a short post is its own summary (a long one
    gets a written one). An unreadable post is stored as unavailable and keeps its URL.

## Stack

| Concern | Choice |
|---|---|
| Language / effects | TypeScript, **Effect v4** (`effect@4.0.6`, pinned via catalog; `effect/unstable/*` may break in minors) |
| Infra as code | **Alchemy** (`alchemy@2.0.0-beta.x`, pinned exact; verify APIs against current docs) |
| Platform | Cloudflare Workers, D1, Vectorize, Queues, R2, KV, Cron Triggers, Service Bindings, Static Assets |
| AI | Classification and summaries: Claude via `@effect/ai` Anthropic provider (`claude-haiku-5-5`). Embeddings: Workers AI `@cf/baai/bge-m3` (Russian + English) |
| Web | **Vue 3** SPA, Vite, vue-router, Tailwind + shadcn-vue, `@effect/atom-vue`, `HttpApiClient` |
| Extension | **WXT** (Firefox/Zen first; keep Safari Web Extension conversion possible) |
| mac-agent | Node + Effect platform, SQLite read of `~/Library/Containers/com.apple.Safari/Data/Library/Safari/CloudTabs.db` (Full Disk Access), under launchd |
| Monorepo | **pnpm** workspaces + catalogs, **Turborepo** |
| Lint / format | **oxlint**, **oxfmt**, `vue-tsc` for `.vue` |
| Tests | Vitest (logic through Effect Layers; component tests only for UI behavior) |

## Repository layout

```
apps/                 bin: entry points only (composition roots, build configs, manifests, migrations, install scripts)
  api/  mcp/  web/  extension/  mac-agent/  migrate/  codegen/  landing/
packages/             lib: all the code, each with its unit tests
  contracts/          the ONLY code shared across contexts
    domain/           Effect Schema: link, tab, device, tag, errors (depends only on effect)
    api/              HttpApi definition
  backend/            links/ enrichment/ search/ tabs/ auth/ digest/ users/ server/ platform/ testing/
  mcp/                auth/ tools-links/ tools-tabs/ tools-digest/ platform/
  web/                links/ search/ open-tabs/ settings/ connect/ auth/ shell/ ui/ api-client/ platform/ checks/
  extension/          capture/ popup/ options/ tab-sync/ device-commands/ build/ platform/
  migrate/            zen/ craft/ importer/
  mac-agent/          cloud-tabs/ tab-sync/
  config/             tsconfig/ oxlint/ vitest/ app-tests/
```

iOS app: [native.md](native.md). An app wires layers and holds what a runtime, build tool or the
deploy reads (Worker or `main.ts`, Vite or WXT config, manifests, icons, launchd plists, migrations,
install scripts). Everything else lives in a package; a file in an app that needs a unit test moves
to a package.

### Tests in apps

`pnpm check:app-tests` (`packages/config/app-tests`) enforces this; turbo runs it before every
`test`.

- **Where.** `apps/<app>/smoke/` or `apps/<app>/e2e/` only, and the app's Vitest config includes
  nothing else. A `*.test.*` or `*.spec.*` elsewhere in `apps/` fails.
- **Only entries.** From the app's own code, these files import only its entries (files a runtime,
  build tool or the deploy loads directly: `src/worker.ts`, `src/main.ts`, `entrypoints/**`,
  `wxt.config.ts`, `vite.config.ts`, …), listed per app in
  `packages/config/app-tests/src/app-entries.ts`. Type-only imports are allowed.
- **`smoke/`: the app in the test process.** Imports an entry (the Worker's `fetch`, the extension's
  background, the WXT config) or checks the app's own files by name (migrations, icons,
  `index.html`, `styles.css`).
- **`e2e/`: the app as its own process.** Starts the app or its installer outside the test process
  (`node:child_process`: `alchemy dev`, `node src/main.ts`, `install.sh`; or Playwright).
- **Swift (`apps/ios`).** Only UI tests in `apps/ios/e2e/`: each case launches the built app with
  `XCUIApplication`, no `@testable import`. Unit tests go in `packages/ios/<package>/Tests`
  (`swift test`).

Workspace globs are `apps/*` and `packages/*/*`. **Packages are never nested inside another
package** (Turborepo rejects it).

## Context isolation

Each context (backend, mcp, web, extension, mac-agent, migrate) is isolated.

| Package lives in | May depend on |
|---|---|
| `packages/contracts/*` | `effect` only |
| `packages/backend/*`, `apps/api` | `contracts/*`, `backend/*` |
| `packages/mcp/*`, `apps/mcp` | `contracts/*`, `mcp/*` |
| `packages/web/*`, `apps/web` | `contracts/*`, `web/*` |
| `packages/extension/*`, `apps/extension` | `contracts/*`, `extension/*` |
| `packages/migrate/*`, `apps/migrate` | `contracts/*`, `migrate/*` |
| `packages/mac-agent/*`, `apps/mac-agent` | `contracts/*`, `mac-agent/*` |
| `apps/codegen` | `contracts/*` |
| `apps/landing` | none (only `config/*`) |
| `packages/ios/*` (Swift, outside pnpm) | each other (see [Swift client](#swift-client)) |
| `packages/config/*` | none (consumed by all) |

Enforced by:

1. Package names prefixed by context (`@stash/contracts-domain`, `@stash/backend-links`,
   `@stash/web-links`, `@stash/ext-capture`, `@stash/mcp-tools-links`, `@stash/config-tsconfig`);
   oxlint `no-restricted-imports` bans other contexts' prefixes per directory.
2. Explicit pnpm dependencies: a package imports only what its `package.json` declares.
3. Per-context tsconfig bases: `workers` (Workers types, no DOM), `web` (DOM, Vue), `extension`
   (DOM, WebExtension types), `node` (mac-agent, migrate).
4. A `CLAUDE.md` in each context (`packages/<context>/` and the matching `apps/<x>/`).

Cross-context features start with a change in `packages/contracts`. Duplicating small logic between
contexts beats sharing it.

### OpenAPI spec

Effect Schema in `packages/contracts` is the source of truth. Clients that cannot import
TypeScript read `packages/contracts/api/openapi.json`: the OpenAPI 3.1 spec of `StashApi` from
`OpenApi.fromApi`, committed so a contract change shows in review as a wire-format change.

- `pnpm --filter @stash/contracts-api openapi` rewrites it; `test/openapi.test.ts` fails when stale.
  oxfmt skips it.
- Every exported schema has an `identifier` (a named component referenced by `$ref`). A
  transformation schema (`Timestamp`, `LinkStatusInput`, `SpaceName`, error schemas) sets it with
  `Schema.annotateEncoded`, or effect names it `<Id>Encoded`; a test rejects names ending in
  `Encoded`.
- Brands are lost on the wire: an ID is a string component whose name ends in `Id`.
- Every time field uses `Timestamp` (`@stash/contracts-domain/timestamp`, ISO 8601). effect@4.0.6
  drops `format: "date-time"`, so the name tells a client it is a date.
- Unions of structs are `anyOf` with no discriminator; each member has a one-value `type` (or
  `kind`, `state`, `_tag`) enum.
- `LinkEvent` (WebSocket of `GET /events`) is added to `components.schemas` by an
  `OpenApi.Transform` on `StashApi` (`api/src/link-event-component.ts`).

### Swift client

The generator reads `openapi.json`, never the TypeScript schemas.

```
packages/contracts/api/openapi.json   committed; CI fails when it is stale
        │  packages/contracts/swift-gen (run by apps/codegen: `pnpm codegen`)
        ▼
packages/ios/api                      Swift package; Package.swift and hand-written code committed,
                                      Sources/StashAPI/Generated and Tests/…/Generated gitignored
```

- `pnpm codegen` writes the generated Swift and conformance fixtures; run it before every Swift
  build and test (`swift test --package-path packages/ios/api`).
- The generator is tested in Vitest: Swift text for a fixture spec is snapshotted
  (`packages/contracts/swift-gen/test/snapshots/fixture/`), and the real `openapi.json` must
  generate. A schema with no mapping fails (`UnsupportedSchema`).
- Conformance fixtures: `@stash/contracts-api/conformance-fixtures` holds synthetic wire values
  decoded and encoded by their TypeScript schema. `pnpm codegen` writes them to
  `Tests/StashAPITests/Generated/fixtures.json`; Swift tests decode and re-encode each.
- Client: hand-written `StashClient(baseURL:token:)` (URLSession, bearer token, JSON, dates) with one
  generated group client per `HttpApi` group (`try await stash.links.get(id:)`). An endpoint named
  after its group is the group's `callAsFunction` (`stash.search(q:)`). `GET /events` is hand-written
  as `stash.events()`; Google redirects are not generated.

| Schema | Swift |
|---|---|
| `Struct` | `struct …: Codable, Sendable, Hashable` with a public memberwise `init` |
| union of literals | `enum …: String, Codable, CaseIterable` (inline ones nested in their struct) |
| union of structs | `enum` with associated values, decoded by the one-value enum on `type`, `kind`, `state` or `_tag` |
| `Timestamp` | `Date` (ISO 8601 with milliseconds) |
| `…Id` string component | `struct …ID: RawRepresentable, Codable, Hashable` |
| other named strings and numbers (`Url`, `TagName`) | `typealias` |
| object without properties (`PasskeyOptions`) | `JSONValue` |
| `NullOr(x)`, optional key | `x?`; a required nullable key is encoded as `null` |
| endpoint | `async throws(…Error)` method on a group client |
| endpoint errors | one `enum` per endpoint: a case per error schema, plus `unexpected(StashFailure)` |

## Package conventions

- kebab-case everywhere (folders, files including `.vue`, `exports` subpaths), enforced by
  `unicorn/filename-case`. Identifiers stay idiomatic TS.
- `exports` is the public API: list each module explicitly, no wildcards, no barrel `index.ts`, no
  `internal/` folders. Every package sets `"sideEffects": false`.
- Just-in-time packages: exports point at `.ts`/`.vue` source; no per-package build.
- Effect-style modules: one concern per module; import domain modules as namespaces
  (`import * as Link from "@stash/contracts-domain/link"`).
- Organize by use case, not file type: flat until more than about 5-7 files, then a folder per
  scenario. Files are `<concept>-<role>` (`links-list-page.vue`, `link-details-atoms.ts`,
  `links-repo.ts`, `save-link.ts`). No `utils/`, `helpers/`, `services/` dumps.
- `import/no-cycle` is on.

```jsonc
// packages/web/links/package.json
{
  "name": "@stash/web-links",
  "sideEffects": false,
  "exports": {
    "./routes": "./src/routes.ts",
    "./link-card": "./src/link-card.vue",
    "./atoms": "./src/atoms.ts"
  },
  "dependencies": {
    "@stash/contracts-domain": "workspace:*",
    "@stash/web-api-client": "workspace:*",
    "@stash/web-ui": "workspace:*"
  }
}
```

## Platform packages

Only a context's `platform` package may touch runtime globals; features depend on Effect services,
apps provide live layers. An oxlint `no-restricted-globals` rule bans `window`, `document`,
`localStorage`, `sessionStorage`, `indexedDB`, `navigator`, `fetch`, `chrome`/`browser` elsewhere
(`.vue` templates exempt).

- `packages/web/platform`: Web APIs. Reuses `@effect/platform-browser` (`BrowserKeyValueStore`,
  `IndexedDb`, `Clipboard`, `Permissions`, `BrowserHttpClient`) and adds `share`, `network`,
  `visibility`, `theme`, `keyboard`, `live-socket` (WebSocket as a stream of text messages),
  `recent-searches` (`localStorage` only). `./testing` has in-memory layers.
- `packages/extension/platform`: `browser.*` (`tabs`, `storage`, `alarms`, `commands`, toolbar
  button, own pages). Browser differences live here: `layerSafari` takes config from the iPhone app
  (`HostApp`, native messaging) instead of extension storage.
- `packages/backend/platform`: Cloudflare bindings (D1, Queue, Vectorize, R2, KV, AI, `LinkEvents`
  Durable Object) as Effect services built from `env`.
- `packages/mcp/platform`: the Service Binding to the api as a typed client.

## Auth

- **Web** sign-in has two ways; a user may have several (Settings → Account links and unlinks them,
  never the last):
  - **Passkeys** (WebAuthn, `@simplewebauthn/server`): discoverable credentials, one button. RP id is
    the host of `WEB_ORIGIN`. User verification required. Challenges live in D1
    (`passkey_challenges`) for 5 minutes, taken once with `DELETE … RETURNING`; `passkeys` keeps the
    public key, counter and whether it syncs.
  - **Google**: OIDC authorization code flow with PKCE, `state` and `nonce` on the web origin
    (`/api/auth/google/start` → Google → `/api/auth/google/callback`), bound to the browser by an
    HttpOnly cookie. The pending flow is in D1 (`google_flows`), taken once. The ID token's RS256
    signature (Google's JWKS, cached for its `max-age`, at most an hour), `iss`, `aud`, `azp`, `exp`
    and `nonce` are checked. The account is matched by `sub`, never by address once linked.
    `GOOGLE_CLIENT_ID` (var) and `GOOGLE_CLIENT_SECRET` (secret) turn it on; without them the button
    is hidden and routes answer 503.

  Nobody has an account without an invite ([Users](#users)), except the **owner** of a new deploy:
  while the owner has no way in, the first Google sign-in with a verified `OWNER_EMAIL` (env, never
  committed) becomes the owner's Google account. Sessions are HttpOnly, Secure, SameSite=Lax cookies
  whose row says which way signed in. Writes are JSON, which a cross-site form cannot send without a
  CORS preflight that only `WEB_ORIGIN` passes. Open sign-in endpoints are rate limited per client IP.
- **MCP** implements OAuth 2.1 for Claude connectors via `@cloudflare/workers-oauth-provider` (state
  in KV). On the custom domain it shares the web origin, so `/authorize` sends the browser through
  the web login (`/login?redirect=/authorize/session?state=…`, redirects only, which works in the
  Claude iOS in-app sheet) and mints the grant's token for the session's user
  (`POST /internal/mcp-tokens/session`); if the upstream transaction can't finish, that token
  revokes itself. Elsewhere (old `workers.dev` origin, stage without a domain, local dev)
  `/authorize` answers 503 and earlier grants keep working.
- **MCP token.** No manual token: authorizing mints a user token `Claude (MCP)` through the api's
  binding-only `InternalApi` entrypoint, kept in the encrypted OAuth grant props. Revoking it in
  Settings → Developer makes Claude sign in again.
- **iPhone app**: a passkey of the web app (RP = the web host, allowed for the app by
  `/.well-known/apple-app-site-association`, served by the web Worker from `APPLE_TEAM_ID`, 404
  without) opens a web session in an ephemeral `URLSession`; the app calls `POST /devices`
  (`kind: "ios"`) and `POST /tokens`, then `POST /auth/logout`, and uses the device token.
- **Extension, Shortcut, iPhone app, mac-agent** use per-device API tokens: only hashes stored,
  individually revocable.
- Every endpoint requires auth, except sign-in ceremonies, the pairing claim and
  `POST /invites/check`. Saving is rate limited per user.

## Users

A Stash has one **owner** and any number of invited **members**. Every row of user data belongs to
exactly one user, and no request, queue message, cron run, search or event of one user reads or
changes another's.

- **`users`**: id, display name, role (`owner` / `member`), daily AI quota, created at. The owner is
  the fixed id `owner`, created by migration ([Auth](#auth)). `user_identities` maps a provider
  account (Google's `sub`) to a user; `passkeys` holds each user's passkeys.
- **Scoping.** `devices`, `links`, `link_tags`, `open_tabs`, `commands`, `sessions`,
  `device_pairings`, `api_tokens`, `digests` carry a required `user_id` (cascading foreign key).
  `tags` are shared names; which link has which tag is per user. One link per canonical URL per user.
  `links_fts` carries `user_id`; every Vectorize vector has `userId` metadata (indexed) that every
  query filters on; D1 has the last word on what a hit may show.
- **`CurrentUser`.** `Authorization` provides `CurrentUser { id, role }`. Every repo method requires
  it in its Effect environment and puts `user_id = ?` in its SQL, so a query without a user does not
  typecheck. Layers never capture a user (`ServiceContext.capture`). The queue consumer takes the
  user from each message's link; each cron job runs once per user, as that user. Another user's id
  answers like a missing one (404).
- **Live stream.** One `LinkEvents` Durable Object per user, named `user:<id>`, never caller-chosen:
  the Worker asks the api who the caller is before handing over the upgrade.
- **Invites.** The owner creates a link in Settings → Members: single use, 7 days, revocable, only
  its hash stored. `/invite/<token>` is the login page; the first sign-in with it creates the
  member. Members cannot invite.
- **Removing a member** (owner only, after confirmation) deletes their sessions and tokens first,
  then vectors, R2 page texts and rows, closes their stream object and clears its storage. Safe to
  repeat if it fails halfway.
- **AI quota.** A member may have `daily_ai_quota` links enriched per UTC day (default 200; owner
  uncapped). Over the cap a link is saved and stays pending; the hourly requeue retries next day.
- **Test.** `packages/backend/server/test/user-isolation.test.ts` reads the endpoints from
  `StashApi` and calls each as one user against another's data; an endpoint without a case fails.

## Spaces

A space is what the user named in the browser to keep tabs apart: the Zen workspace, else the tab
group (`browser.tabGroups`, feature-detected), else the container (`browser.contextualIdentities`,
feature-detected), else none. The extension's `SpaceOf` service resolves it; saves and tab reports
send it.

Zen today:

- Extensions cannot read a tab's Zen workspace, so no space comes from a workspace.
- Zen's tab groups are its **folders**: a tab in a folder has the folder's name as its space.
- A tab in no folder takes its container's name (`contextualIdentities.get(cookieStoreId)`). A Zen
  workspace with a default container opens its tabs there, so naming the container after the
  workspace gives its tabs that space. Container colors map onto the tab-group palette (turquoise is
  cyan; `toolbar` is no color).
- `tabs.query` returns only the tabs of the workspace on screen (zen-browser/desktop#11210), so a Zen
  tab report covers that workspace; the Zen guide in Settings says so.

Model:

- `Space` (`@stash/contracts-domain/space`) is `{ name, color? }`: name trimmed, at most 200
  characters; color from the tab-group palette. Two names are one space when equal ignoring case
  (`space_key`, the name lowercased).
- A link keeps the space of its last save that had one; a save without one leaves it. Not edited by
  hand.
- `GET /links?space=`, `GET /search?space=` filter by it; `GET /spaces` lists the user's spaces with
  link counts (done included), most links first, named as on the most recently changed link. Open now
  groups a device's tabs by space when present, else window: windows first, then spaces.

## Device mode

Each device has `Device.mode`:

- **`view`** (default): the device reports tabs and spaces; Stash changes nothing in it. The api
  queues no command (`POST /devices/:id/commands` answers 409 `Conflict` saying how to switch), Done
  only saves the tab as a done link (`POST /tabs/archive` answers `command: null`), auto-done skips
  the device, and the extension acks `failed` on a command that arrives anyway.
- **`control`**: Close on device and Done close the tab there; the iPhone app's "Open on <device>"
  sends an `open-url` command with the link's space; the extension popup and that command open a
  saved link in its space: the tab group of that name in the current window, created with the
  space's color if missing (`OpenInSpace` in `@stash/ext-platform/browser-spaces`, over the same
  `TabGroups` as `SpaceOf`; Zen workspaces are reached as their folder group).
- Only a `zen` device asks for commands, so only it takes them (`takesCommands` in
  `@stash/backend-tabs`, `controlled` in Open now): a Mac agent device in `control` is refused like
  view-only and offers no Close on device. Devices that existed at migration 0029 are `control`.
- `PATCH /devices/:id` with `{ mode }`: the signed-in user for any of their devices (Settings →
  Devices & connections, a segmented control per browser; iPhone and Mac agent have none), a device
  token only for itself (the extension options page, which waits for the api's answer). Another
  user's device is 404. The api then sends `device.updated`; the extension reads its mode on every
  command poll (once a minute) and keeps it in storage for the popup.

## Silent devices

A browser that stops reporting (unsigned extension gone after restart, revoked token) must not pass
its last snapshot off as live.

- **The rule lives in the api** (`device-silence.ts` in `@stash/backend-tabs`). A device is in touch
  when its token is used (written at most once a minute), it saves, or it reports tabs; the latest
  is its `lastSeenAt`. The extension's heartbeat is tab-sync's 5-minute alarm (it asks for commands
  every minute in either mode). A `zen` device that has reported tabs and has not been in touch for
  over 3 heartbeats (15 minutes) is **silent**. iPhone and Mac agent devices are never silent (the
  Mac agent posts only changes, so a quiet one looks dead).
- `GET /tabs` gives each device `lastSeenAt` and `silent`. A `tabs.updated` means it is in touch
  again, so clients lay it over the answer as not silent.
- **Open now** keeps its tabs under a quiet banner ("Zen on Work laptop hasn't reported since 22
  Nov. Its tabs may be out of date.") with Reconnect (Settings → Devices & connections, the
  extension's guide). Its tabs are never Stale; Done and Close on device are off; Save works.
  Auto-done skips it.
- **Settings → Devices** says "Not reporting since 22 Nov", with Reconnect and Remove
  (`DELETE /devices/:id`, signed-in user only: removes the device with its tokens, open tabs and
  commands; saved links stay).
- **The extension popup** says Not connected when the api rejects its token ("Stash no longer
  accepts this browser") with Reconnect, which opens the options page with pairing started.

## Data model

- `links`: id, url, canonical_url, title, status (`new` → `seen` when opened → `done`; the api maps
  an old client's `archived` to `done`), type (`article` / `video` / `tool` / `repo` / `other`),
  summary, language, image_url (remote `og:image` or YouTube thumbnail, never proxied or stored),
  author (YouTube channel, page author, or a post's `@handle`), post (for a post on X: JSON of the
  contract's `Link.LinkPost` or the unavailable marker), source_device_id, created_at, updated_at
  (stamped by triggers; what `updatedSince` filters on), enriched_at, enrichment_error,
  enrichment_attempts (hourly requeues, capped), space / space_key / space_color
  ([space](#spaces)), metadata_version (image/author version the link was read for; the hourly cron
  backfills older enriched links once)
- `tags`, `link_tags`
- `devices`: id, name, kind (`zen` / `ios` / `mac-agent`), mode ([Device mode](#device-mode)),
  tabs_taken_at, tabs_window_start / tabs_window_count (per-device limit on tabs reports)
- `open_tabs`: device_id, url, title, opened_at, last_seen_at, last_active_at, window_id,
  window_name, space_name, space_color, favicon_url (replaced per snapshot)
- `commands`: id, device_id, kind (`close-tab`, `open-url`, …), payload, status
- `api_tokens`: id, user_id, device_id (null for a user token), name (user tokens only), hash,
  created_at, revoked_at
- `users`, `user_identities`, `invites` (token hash, expires_at, revoked_at, accepted_at /
  accepted_by), `ai_usage` (links enriched per user and UTC day); every table above but `tags` has
  `user_id` ([Users](#users))
- FTS5 virtual table over title / summary / text with `user_id`. Embeddings in Vectorize keyed by
  link id with `userId` metadata. Full text and transcripts in R2.

## Public repository hygiene

- No secrets in git. Secrets live in Proton Pass; `.env` holds `pass://…` references and is
  gitignored; `.env.example` is committed. Run secret-needing commands as
  `pp run --env-file .env -- <cmd>`.
- `.alchemy/` state is gitignored.
- Personal values (domain, `OWNER_EMAIL`, account ID) come from env. The one committed, at the
  owner's request, is stage `prod`'s hostname.
- User data never enters git: migration dumps go to a gitignored folder, fixtures are synthetic.
- Stage `prod` serves web, the api under `/api` and MCP under `/mcp` on one hostname
  ([deploy.md](deploy.md#custom-domain)). Other stages deploy to `*.workers.dev`.
