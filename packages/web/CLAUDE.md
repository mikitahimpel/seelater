# CLAUDE.md — packages/web

Read the root [CLAUDE.md](../../CLAUDE.md) first. The deployable is `apps/web`.

## Packages

| Package | Name | Contents |
|---|---|---|
| `links/` | `@stash/web-links` | Inbox feeds, link rows and page, `save-typed-link`, `/save` |
| `search/` | `@stash/web-search` | Header `search-box`, search bar, URL state, results; `/search` redirects to the Inbox |
| `open-tabs/` | `@stash/web-open-tabs` | "Open now": device tabs, row actions, live from `tabs.updated` |
| `settings/` | `@stash/web-settings` | `/settings/<section>`: account, security, devices, members, developer; theme and members atoms; onboarding card |
| `connect/` | `@stash/web-connect` | "Devices & connections" section, per-source guides, extension pairing |
| `auth/` | `@stash/web-auth` | Login and invite pages, `me` atom, auth guard, account menu |
| `shell/` | `@stash/web-shell` | Router, layout, header, prefetch, shortcuts, atom registry with live layers |
| `checks/` | `@stash/web-checks` | Browser checks of the built app and their fixtures |
| `ui/` | `@stash/web-ui` | Design system ([docs/design.md](../../docs/design.md)), dev-only `/_ui` gallery |
| `api-client/` | `@stash/web-api-client` | `HttpApiClient` from contracts, shared atoms (`@effect/atom-vue`), live patches |
| `platform/` | `@stash/web-platform` | Web APIs as Effect services |

## Depends on

- `@stash/contracts-*` (types and schemas; call the API only through `@stash/web-api-client`),
  `@stash/web-*`, `@stash/config-*`, catalog packages.
- Never `@stash/backend-*`, `@stash/mcp-*` or `@stash/ext-*` (oxlint).
- tsconfig base `@stash/config-tsconfig/web.json`. A package with `.vue` files uses
  `vue-tsc --noEmit -p tsconfig.json` and `"typescript": "catalog:vue"` (TypeScript 6); others use
  `tsc` and `catalog:` (see `packages/config/oxlint/README.md`).

## Platform

`@stash/web-platform` is the only package that touches `window`, `document`, `localStorage`,
`sessionStorage`, `indexedDB`, `navigator` or `fetch` (`.vue` templates are exempt). Features
depend on its Effect services; `@stash/web-shell/app-registry` provides the live layers and
`./testing` the in-memory ones.

## Rules

- State lives in atoms (`@effect/atom-vue`) wrapping Effect programs. Components read atoms and
  call actions.
- A feature exports `./routes` and the components others may use; the shell mounts the routes.
- Api queries (`ApiAtoms.query`, `ApiAtoms.pages`) are cached and revalidated. A feature whose page
  is a header tab exports `preload` and `prefetch` (`ApiAtoms.prefetch`) from `./routes`.
- Skeleton only after 150 ms, then at least 300 ms (`useDelayedLoading`,
  `@stash/web-ui/use-delayed-loading`). A failed load with nothing cached is `<ErrorState>` with a
  Retry.
- **Nothing moves when data arrives.** A skeleton is the real layout with placeholder blocks
  (`MediaRowSkeleton`, `CompactRowSkeleton`, `ListRowSkeleton`, `GroupHeader placeholder`,
  `Skeleton`). A page frame is the same loading, loaded, empty and failed (`PageHeader`
  `subtitle=""` until counts are there). `pnpm --filter @stash/web check:loading` measures it.
- **Links update live, in place.** `@stash/web-api-client/live-links` holds one WebSocket to
  `/events` while the tab is visible and records events in `link-patches`; `ApiAtoms.query` and
  `ApiAtoms.pages` lay the patches over their answers (`updatedAt` decides; a deleted link leaves
  its lists). A newest-first list passing `accepts` to `ApiAtoms.pages` also gets unseen links by
  `createdAt`. Features need no code for this: keep api answers plain data with whole `Link`s.
  `tabs.updated` and `device.updated` go to `tab-patches`, laid over `GET /tabs` by
  `OpenTabsAtoms.live`. Catch-up uses `GET /links?updatedSince=`. `check:live-updates` checks it.
- Any 401 sends the user to login, then back (`@stash/web-auth/auth-guard`). Pages don't handle
  `Unauthorized`.
- Rows: links are `<MediaRow>`s under `<GroupHeader>`s (a post on X is `<MediaRow meta-first>`
  with `<PostByline size="row">`); open tabs are `<CompactRow>`s; other lists are `<ListRow>`s.
  Every media row in a list has one height; a list with tags passes the `tags` slot on every row.
  See [docs/design.md](../../docs/design.md) ("Media rows", "Open now", "Post page").
- A post's page uses `<PostCard>`, `<PostByline>`, `<PostText>`, `<PostMedia>`. Remote pictures
  load lazily with `referrerpolicy="no-referrer"`; a video only inside `<PostMedia>`.
- Pictures are drawn by the kit's `<MediaFit>`. Pass `aspect` when the data has the size. Big media
  are at most `min(70vh, 640px)` tall (`@stash/web-ui/media-shape`).
- A page starts with `<PageHeader>`; spacing and control hierarchy follow
  [docs/design.md](../../docs/design.md) ("Layout rules"). At most one `primary` per screen.
- Shared visual components go in `@stash/web-ui`; feature-specific ones stay in the feature.
- **Feature code doesn't style controls or rows.** In `links`, `search`, `open-tabs`, `settings`,
  `auth`, `connect`, `shell` and the `/_ui` gallery, templates use only layout utilities (`flex`,
  `grid`, `gap-*`, `w-*`/`min-w-*`/`max-w-*`, `overflow-*`, `truncate`, `hidden`/`sm:`), the kit's
  text roles and colors (`text-meta`, `text-body`, `text-label`, `text-muted-foreground`,
  `text-signal`) and SVG `fill-*`/`stroke-*`. No `h-*`, padding, margins (except `*-auto`),
  `rounded-*`, `border-*`, `bg-*`, `font-*`, `text-xs|sm|[..]`, `tactile-*`. Controls and rows come
  from `@stash/web-ui` at a kit size (`sm` 32, `md` 36, `lg` 44). Need a look the kit lacks? Add it
  to the kit. Enforced by `apps/web/smoke/feature-classes.test.ts` and
  `pnpm --filter @stash/web audit:layout` ([docs/design.md](../../docs/design.md#layout-audit)).

## Shell

`@stash/web-shell` holds the router, layout, header and atom registry. `apps/web` mounts it.
`test/app-shell.test.ts` tests it as a whole.

- Adding a page: export routes from the feature, mount them in `featureRoutes` of
  `src/app-router.ts`. Keep route names `links`, `open-tabs`, `settings`, `settings-<section>`.
- ⌘K / Ctrl+K and `/` focus the header search field (`AppShortcuts.searchField`). Inbox keys live
  in `@stash/web-links/inbox-shortcuts`.
- Redirects, kept for old links and the extension: `/search?q=…` to `/links?q=…`,
  `/connect[?guide=…]` to `/settings/devices[?guide=…]`, the one-page Settings addresses to their
  section (`@stash/web-settings/routes`).
- `src/app-header.vue` uses the kit's `AppBar`: nav tabs (Inbox, Open now), `search-box` (the only
  search entry and the only place to type a link to save), and `@stash/web-auth/account-menu`
  (name, Settings, theme switch, sync status). Phones get a bottom nav.
- Theme atoms are `@stash/web-settings/theme-atoms`; `app-registry.ts` provides the `Theme` layer.
- `src/ui-gallery-route.vue`: dev-only `/_ui` page (`devRoutes`, dropped from production).
- `src/app-prefetch.ts`: `preload`/`prefetch` of header tabs and Settings by route name.
  `src/app-network.ts`, `src/app-shortcuts.ts`, `src/app-registry.ts` wire platform services.

## Checks

`@stash/web-checks` runs Playwright checks of the built app. Each runner exports `run(appDir)`;
`apps/web/scripts` has one entry per runner. PNGs go to `docs/screenshots/` (commit them with any
visual change). Paths are under `checks/src/`. The browser checks share `STASH_AUDIT_PORT`
(default 4179) and reuse whatever answers there.

| Script (`pnpm --filter @stash/web …`) | Runner | Checks |
|---|---|---|
| `check:live` | `live-session/live-session-check.ts` | Deployed origin: same-origin api, session cookie, live stream; `STASH_MCP_URL`, `STASH_OLD_WEB_URL` add more ([docs/deploy.md](../../docs/deploy.md#check-a-deploy)) |
| `screenshots` | `screenshots/screenshots.ts` | Every page, both themes, 1440 and 390 wide, seeded and empty; fails on horizontal scroll or an unnamed button |
| `audit:layout` | `layout-audit/layout-audit.ts` | Pages against control tokens and spacing ([docs/design.md](../../docs/design.md#layout-audit)); CI `layout-audit` |
| `check:tab-switch` | `tab-switch/tab-switch.ts` | Visited tab under 100 ms, no skeleton, no refetch, scroll kept; `STASH_SWITCH_CPU`, `STASH_SWITCH_NETWORK=slow`, `STASH_SWITCH_API_DELAY`, `STASH_SWITCH_PROFILE=<dir>` |
| `check:loading` | `loading-states/loading-states.ts` | Skeleton boxes vs loaded content, CLS; `--screenshots` |
| `check:live-updates` | `live-updates/live-updates.ts` | Event stream: pending row to summary, new link on top, tab opened and closed, CLS at most 0.01, no reload or request |
| `walk:sign-in` | `walks/sign-in-walk.ts` | Passkey and Google sign-up and sign-in against the real api (`alchemy dev`, fake OpenID provider) |
| `walk:connect` | `walks/connect-walk.ts` | Each Connect guide, extension approve page, `/search?q=`, `/save` against `Fixtures.connectable` |

`check:tab-switch`, `check:loading`, `check:live-updates` and `walk:connect` run after a build.

Fixtures: `fixtures/layout-fixtures.ts` (synthetic links, tabs, devices; `seeded(now, { tabs })`),
`fixtures/preview-images.ts` (SVG previews, answered for `https://example.com/previews/*`),
`fixtures/preview-server.ts`, `fixtures/check-clock.ts`. Open every browser context with
`CheckClock.newContext` and date fixtures with `CheckClock.now()`, never `Date.now()` or
`browser.newContext` (`test/check-clock.test.ts`).

## Testing

Vitest. Test atoms, actions and data shaping through Layers with `@stash/web-platform/testing` and
a fake api client. Component tests only for real behavior, not markup snapshots.
