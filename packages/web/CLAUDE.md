# CLAUDE.md — packages/web

Root [CLAUDE.md](../../CLAUDE.md) first. Deployable: `apps/web`.

## Packages (`@seelater/web-<dir>`)

| Dir | Contents |
|---|---|
| `links/` | Inbox feeds, link rows and page, `save-typed-link`, `/save` |
| `search/` | header `search-box`, URL state, results; `/search` redirects to the Inbox |
| `open-tabs/` | "Open now": device tabs, row actions, live from `tabs.updated` |
| `settings/` | `/settings/<section>`, theme and members atoms, onboarding card |
| `connect/` | "Devices & connections", per-source guides, extension pairing |
| `auth/` | login and invite pages, `me` atom, auth guard, account menu |
| `shell/` | router, layout, header, prefetch, shortcuts, atom registry with live layers |
| `checks/` | Playwright checks of the built app and fixtures |
| `ui/` | design system ([docs/design.md](../../docs/design.md)), dev-only `/_ui` gallery |
| `i18n/` | message catalogs (`messages/<language>.json`), translator, `useI18n` |
| `api-client/` | `HttpApiClient`, shared atoms (`@effect/atom-vue`), live patches |
| `platform/` | Web APIs as Effect services; `./testing` |

## Dependencies

- `contracts-*` (call the API only through `web-api-client`), `web-*`, `config-*`, catalog
  packages. Never `backend-*`, `mcp-*`, `ext-*`.
- tsconfig `@seelater/config-tsconfig/web.json`. A package with `.vue` files uses
  `vue-tsc --noEmit -p tsconfig.json` and `"typescript": "catalog:vue"`; others `tsc` and
  `catalog:` (see `packages/config/oxlint/README.md`).
- Only `web-platform` touches `window`, `document`, `localStorage`, `sessionStorage`,
  `indexedDB`, `navigator`, `fetch`. `web-shell/app-registry` provides the live layers.

## Rules

- State lives in atoms (`@effect/atom-vue`) wrapping Effect programs; components read atoms and
  call actions.
- A feature exports `./routes` and shared components; the shell mounts the routes. A header-tab
  page also exports `preload` and `prefetch` (`ApiAtoms.prefetch`) from `./routes`.
- Api queries (`ApiAtoms.query`, `ApiAtoms.pages`) are cached and revalidated.
- Skeleton only after 150 ms, then at least 300 ms (`useDelayedLoading`). A failed load with
  nothing cached is `<ErrorState>` with Retry.
- **Nothing moves when data arrives.** A skeleton is the real layout with placeholder blocks
  (`MediaRowSkeleton`, `CompactRowSkeleton`, `ListRowSkeleton`, `GroupHeader placeholder`,
  `Skeleton`); a page frame is identical loading, loaded, empty, failed (`PageHeader subtitle=""`
  until counts exist). `pnpm --filter @seelater/web check:loading` measures it.
- **Links update live, in place.** `@seelater/web-api-client/live-links` holds one WebSocket to
  `/events` while the tab is visible and records events in `link-patches`; `ApiAtoms.query` and
  `pages` lay patches over answers (`updatedAt` decides; deleted links leave lists). A
  newest-first list passing `accepts` to `ApiAtoms.pages` also gets unseen links by `createdAt`.
  Features need no code: keep api answers plain data with whole `Link`s. `tabs.updated` and
  `device.updated` go to `tab-patches`, laid over `GET /tabs` by `OpenTabsAtoms.live`. Catch-up
  uses `GET /links?updatedSince=`. `check:live-updates` checks it.
- **Every word on screen comes from the catalog.** `useI18n()` (`@seelater/web-i18n/i18n`) gives
  `t(key, values)` (ICU messages: `{count, plural, one {# link} other {# links}}`), `number`,
  `date`, `relative`, `list`; pure view code takes a `Translator` instead of returning English,
  and an atom that builds words reads `@seelater/web-i18n/translator-atom` (the shell keeps it
  current, so the atom follows a language change).
  Keys are `<package>.<area>.<name>` in `packages/web/i18n/messages/en.json`, the source; every
  other `messages/<language>.json` has exactly its keys, placeholders and the plural forms its
  language needs (`test/catalogs.test.ts`). A new language is one new file. Brand and product names
  (SeeLater, Claude, Chrome, Safari) stay as they are; a link's own title, summary and tags are
  never translated. `apps/web/smoke/untranslated-text.test.ts` fails on English in a template
  or in code (a sentence, or a capitalised word in a field such as `title` or `label`).
- The language is the stored choice, else `navigator.languages` matched to the catalogs, else
  English (`@seelater/web-shell/app-i18n`, `@seelater/web-platform/locale`), set on `<html lang>`
  and chosen in the account menu. The tab's title ("Inbox · SeeLater") and the meta description
  follow it; the share preview (`og:*` in `index.html`) stays English, as crawlers run no script.
- Any 401 goes to login and back (`@seelater/web-auth/auth-guard`); pages don't handle `Unauthorized`.
- Rows: links are `<MediaRow>` under `<GroupHeader>` (a post on X: `<MediaRow meta-first>` with
  `<PostByline size="row">`); open tabs `<CompactRow>`; other lists `<ListRow>`. All media rows in
  a list share one height; a list with tags passes the `tags` slot on every row. See
  [docs/design.md](../../docs/design.md) ("Media rows", "Open now", "Post page").
- A post's page uses `<PostCard>`, `<PostByline>`, `<PostText>`, `<PostMedia>`. Remote pictures
  load lazily with `referrerpolicy="no-referrer"`; video only inside `<PostMedia>`.
- Pictures use `<MediaFit>`; pass `aspect` when known. Big media at most `min(70vh, 640px)`
  (`@seelater/web-ui/media-shape`).
- A page starts with `<PageHeader>`; spacing and hierarchy follow
  [docs/design.md](../../docs/design.md) ("Layout rules"). At most one `primary` per screen.
- Shared visual components go in `@seelater/web-ui`; feature-specific ones stay in the feature.
- **Feature code doesn't style controls or rows.** In `links`, `search`, `open-tabs`, `settings`,
  `auth`, `connect`, `shell` and `/_ui`, templates use only layout utilities (`flex`, `grid`,
  `gap-*`, `w-*`/`min-w-*`/`max-w-*`, `overflow-*`, `truncate`, `hidden`/`sm:`), the kit's text
  roles and colors (`text-meta`, `text-body`, `text-label`, `text-muted-foreground`,
  `text-signal`) and SVG `fill-*`/`stroke-*`. No `h-*`, padding, margins (except `*-auto`),
  `rounded-*`, `border-*`, `bg-*`, `font-*`, `text-xs|sm|[..]`, `tactile-*`. Controls and rows come
  from `@seelater/web-ui` at a kit size (`sm` 32, `md` 36, `lg` 44); a missing look goes into the
  kit. Enforced by `apps/web/smoke/feature-classes.test.ts` and
  `pnpm --filter @seelater/web audit:layout` ([docs/design.md](../../docs/design.md#layout-audit)).

## Shell

`@seelater/web-shell` (router, layout, header, atom registry) is mounted by `apps/web`;
`test/app-shell.test.ts` tests it whole.

- New page: export routes from the feature, mount in `featureRoutes` of `src/app-router.ts`.
  Route names: `links`, `open-tabs`, `settings`, `settings-<section>`.
- ⌘K / Ctrl+K open the command bar (`command-bar.vue`, `AppShortcuts.commandBar`); `/` focuses the
  header search (`AppShortcuts.searchField`); Inbox keys in `@seelater/web-links/inbox-shortcuts`.
  A phrase typed in the header search becomes filter chips on Enter (`web-search/search-intent`).
- Redirects kept for old links and the extension: `/search?q=…` to `/links?q=…`,
  `/connect[?guide=…]` to `/settings/devices[?guide=…]`, old one-page Settings addresses to their
  section (`@seelater/web-settings/routes`).
- `src/app-header.vue` uses the kit's `AppBar`: tabs (Inbox, Open now), `search-box` (the only
  search entry and the only place to type a link to save), the theme switch,
  `@seelater/web-auth/account-menu`.
  Phones get a bottom nav.
- The header tabs' pages (Inbox, Open now) stay mounted in `<KeepAlive>` (`app-layout.vue`) while
  another page shows, so going back shows the list as it was. Such a page starts its keys and asks
  again for stale queries in `onActivated`, stops its keys in `onDeactivated`, and doesn't read
  another page's route.
- Theme atoms: `@seelater/web-settings/theme-atoms`; `app-registry.ts` provides the `Theme` layer.
  `src/theme-control.vue` binds them to the kit's `ThemeSwitch`, shown in the header and, on
  public pages (sign-in, invite), in the kit's `PublicBar` from `app-layout.vue`.
- `src/ui-gallery-route.vue`: dev-only `/_ui` (`devRoutes`). `src/app-prefetch.ts`: header-tab and
  Settings prefetch. `app-network.ts`, `app-shortcuts.ts`, `app-registry.ts` wire platform services.

## Checks

`@seelater/web-checks` (under `checks/src/`): each runner exports `run(appDir)`; `apps/web/scripts`
has one entry per runner. PNGs go to `docs/screenshots/` (commit them with any visual change).
Browser checks share `SEELATER_AUDIT_PORT` (default 4179) and reuse whatever answers there.

| Script (`pnpm --filter @seelater/web …`) | Runner | Checks |
|---|---|---|
| `check:live` | `live-session/live-session-check.ts` | deployed origin: same-origin api, session cookie, live stream; `SEELATER_MCP_URL`, `SEELATER_OLD_WEB_URL` add more ([docs/deploy.md](../../docs/deploy.md#check-a-deploy)) |
| `screenshots` | `screenshots/screenshots.ts` | every page, both themes, 1440 and 390 wide, seeded and empty; fails on horizontal scroll or an unnamed button; `SEELATER_SCREENSHOTS_VIEWS` (name prefixes), `SEELATER_SCREENSHOTS_DIR` |
| `audit:layout` | `layout-audit/layout-audit.ts` | control tokens and spacing ([docs/design.md](../../docs/design.md#layout-audit)); CI `layout-audit` |
| `check:tab-switch` | `tab-switch/tab-switch.ts` | visited tab under 100 ms, no skeleton, no refetch, scroll kept; `SEELATER_SWITCH_CPU`, `SEELATER_SWITCH_NETWORK=slow`, `SEELATER_SWITCH_API_DELAY`, `SEELATER_SWITCH_PROFILE=<dir>` |
| `check:loading` | `loading-states/loading-states.ts` | skeleton boxes vs loaded content, CLS; `--screenshots` |
| `check:live-updates` | `live-updates/live-updates.ts` | event stream: pending row to summary, new link on top, tab opened and closed, CLS at most 0.01, no reload |
| `walk:sign-in` | `walks/sign-in-walk.ts` | passkey and Google sign-up and sign-in against the real api (`alchemy dev`, fake OpenID) |
| `walk:connect` | `walks/connect-walk.ts` | each Connect guide, extension approve page, `/search?q=`, `/save` against `Fixtures.connectable` |

`check:tab-switch`, `check:loading`, `check:live-updates`, `walk:connect` run after a build.

`SEELATER_CHECK_LOCALE` (`ru`, `pl`) runs the browser checks in that language.

Fixtures: `fixtures/layout-fixtures.ts` (`seeded(now, { tabs })`), `preview-images.ts` (answered
for `https://example.com/previews/*`), `preview-server.ts`, `check-clock.ts`. Open every browser
context with `CheckClock.newContext` and date fixtures with `CheckClock.now()`, never
`Date.now()` or `browser.newContext` (`test/check-clock.test.ts`).

## Testing

Vitest: atoms, actions and data shaping through Layers with `@seelater/web-platform/testing` and a
fake api client. Component tests only for real behavior, no markup snapshots.
