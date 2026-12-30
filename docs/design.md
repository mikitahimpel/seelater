# SeeLater tactile: design system

Code: `packages/web/ui` (`@seelater/web-ui`: `src/styles.css`, components); theme switch in
`@seelater/web-platform/theme`. In dev `/_ui` shows every primitive.

Keyboard-first, quiet chrome. Hierarchy from spacing and hairlines, not cards or badges. No glow,
glass, gradient washes, emoji or explainer copy. Colours, fonts, radii, type scale, spacing and
motion come from `@seelater/config-design-tokens` (`packages/config/design-tokens`, values from the
iPhone app; its README maps each to iOS), shared with the landing. Fonts: the system's (SF Pro on
Apple devices) for UI, `ui-monospace` (keys, device code, chart axis labels).

## Tokens

These win over everything below. Defined in `packages/web/ui/src/styles.css` and
`src/control/control-variants.ts`; the layout audit fails CI on drift.

| Token | Value | Tailwind |
|---|---|---|
| Control height | sm 32 · md 36 · lg 44 | `h-control-sm` · `h-control-md` · `h-control-lg` |
| Phone hit area | tappable controls at least 44 tall, same look | `hit-area` (`::after` below `sm`) |
| Radius | capsule for every control, field, segmented control and chip (as iOS) · 8 rows and menu items · 12 surfaces (cards, menus, dialogs, toasts) | `rounded-pill` · `rounded-control` · `rounded-surface` |
| Surface | iOS fills, no bevel, gradient or inset shadow: `raised` (button, menu trigger, chip on: quaternary fill) · `primary` (one per screen: label colour, page colour text) · `sunken` (input, search, segmented track, chip off, tag: tertiary fill) · `ghost` (row and toolbar actions); press scales to 0.97; one focus ring | `controlSurfaces` |
| Text | iOS scale from the shared tokens: page title 34/41 bold (large title) · detail title 28/34 bold · row title 15/20 semibold (16/20 on phones) · label 14/500 · body 14/400 · meta 13/400 muted; reading 16/1.6 | `text-large-title` `text-title` `text-row-title` `text-label` `text-body` `text-meta` `text-prose` |
| Mono | only `Kbd`, device code, chart axis labels, read-only copyable values (`<Input mono>`) | `font-mono` |
| Guides | `StepList`, `Step`, quiet `Disclosure` for advanced options | `@seelater/web-ui/step-list`, `/step`, `/disclosure` |
| Spacing | 4 · 8 · 12 · 16 · 24 · 32 · 48 | `1 2 3 4 6 8 12` |
| Content edge | header, section headers, rows, cards, empty states share one left/right x; `ListRow` background reaches 12px past; `MediaRow` box on the edges, content 12px inside | |

- Row titles are not underlined (`ListRowTitle`, `data-row`); `TextLink` is for prose.
- Row and section actions: `ghost` or `secondary`, `sm`. One `primary` per screen. One group, one
  verb style.
- Sizes: page primary field and button `md`; filter bars, row and section actions `sm`; Search main
  field and login actions `lg`.
- Feature code (`packages/web/{links,search,open-tabs,settings,auth}`, `apps/web`) uses only layout
  utilities (flex, grid, gap on the scale, widths, overflow, breakpoint visibility), text roles and
  colors. `apps/web/smoke/feature-classes.test.ts` fails on heights, padding, margins, radii,
  borders, backgrounds, fonts, text sizes; anything more becomes a kit component.
- `packages/extension/look/src/tokens.css` is a hand-kept copy of the color and surface tokens.

## Colors

| token | from | dark | light |
|---|---|---|---|
| background | `--sl-color-background` | `#000000` | `#ffffff` |
| surface | `--sl-color-surface` | `#1c1c1e` | `#ffffff` |
| foreground | `--sl-color-label` | `#ffffff` | `#000000` |
| muted-foreground | `--sl-color-label-secondary` | `#98989f` | `#66666b` |
| hairline, row hairline | `--sl-color-separator-row` | `#2c2c2e` | `#e5e5ea` |
| accent (stale, unread, match; never decoration) | `--sl-color-copper` | `#ff9a55` | `#cc5f26` |
| destructive | `--sl-color-destructive` | `#ff453a` | `#d70015` |

- The kit's names alias the shared `--sl-*` tokens in `styles.css`; change a value in
  `packages/config/design-tokens/src/design-tokens.ts`, never here.

- Control surfaces (`raised`, `primary`, `sunken`, `pressed`, `key`) alias the shared fills and
  label colours (`--sl-color-fill*`, `--sl-color-label`), so they follow the theme with the tokens;
  `row-selected` and `link` are still the kit's own per theme in `styles.css`.
- Overlays: `rgba(0,0,0,.3)` light, `.6` dark. Focus: 2px ring, foreground at 40%, never removed.
- `packages/web/ui/test/contrast.test.ts`: ≥4.5:1 for text/background pairs in both themes, ≥3:1
  for the accent as a mark (it resolves `--sl-*` from the tokens package). Light accent is 4:1:
  marks only (ticks, dots, bars). Keep tokens as `#rrggbb`.

## Layout

### Spacing and page

| px | use |
|---|---|
| 4 | title and subtitle, icon and label in a control |
| 8 | chips and buttons in a row |
| 12 | row padding, section header to first row |
| 16 | side padding on phones |
| 24 | between sections (`gap-6`), side padding from `sm` |
| 32 | top of content under header |
| 48 | page header to content, empty and error states |

Page content: max 960px, centred, same width as the header.

### Page header

`<PageHeader>` (`@seelater/web-ui/page-header`): the page's only `h1` (34/41 bold, iOS large title) and one muted line
(`6 unread · 30 saved in 30 days`) that keeps its place when empty (`subtitle=""`). Primary action
in `#actions` (Open now: Add device; Inbox, Settings: none). Sections use `<SectionHeader>`
(14/500). Own 24px bottom margin.

### Control hierarchy

| Control | Look |
|---|---|
| Navigation | text tabs, the current one on a capsule (sunken fill) as iOS's tab bar |
| Primary action | `primary`, at most one per screen |
| Real actions | `raised` |
| Row and section actions | `ghost` or `secondary`, `sm` |
| View switch | `SegmentedControl`, `sm` in filter bars |
| One-of-many filter | `FilterMenu` (`Type: Any ▾`), `sm` |
| Toggle filters | `ToggleChip`, `sm` |

A filter bar is one row of `sm` controls on one centre line.

### Media rows

Links (Inbox, Search, `/save` result) are `MediaRow`s.

- Every row one height: 114px from `sm`, 120px on phones (88px without tags line). Nothing wraps
  or grows; an empty line keeps its place. Only the selected row is taller (action bar).
- Preview 16:9, 160×90 (110×62 phones), radius 8, `imageUrl`, lazy, `referrerpolicy="no-referrer"`.
  Video: play mark. YouTube without `imageUrl`: `i.ytimg.com/vi/<id>/hqdefault.jpg`.
- `MediaFit`: ratio 1.3 to 2.1 fills the box anchored `object-position: 50% 30%`; other shapes show
  whole over a blurred darkened copy (second `<img>`). Shape from the post's media size, else
  measured on load; the box never changes.
- No image or it fails: generated cover (`MediaThumb`, `.media-cover`): gradient hue from a hash of
  the host, favicon (28px, 20px phones; `/favicon.ico` of the origin, lazy, no referrer), host below;
  initial if the favicon fails. Non-web URL: neutral tile with initial.
- Title 15/600, 16/600 on phones (`text-row-title`), one line ellipsis (two on phones), accent dot while new, full
  title in `title`, without the site's own name (`@seelater/web-ui/site-title`; stored title keeps
  it). It is the row's target (whole row).
- One meta line, muted 13: host · channel or author · age · device (device hidden on phones). Only
  the author shortens. Link being enriched ends it with `summarizing…` on phones.
- Summary: one line from `sm`. Tags: 24px capsule chips with the tag's name alone (no `#`, as on
  iOS), one line (`TagLine`), three then `+n`; on phones under the preview, across the row.
- Post on X (`MediaRow meta-first`): meta line first with `PostByline` (16px round picture, name,
  verified mark, @handle shortens first), age, device, unread dot; then the post's words in two
  lines (`MediaRowTitle :lines="2"`, 14/20). Preview: first photo or video poster; else author's
  picture (48px, 36 phones) on the cover. Unreadable: ordinary row, `Post unavailable`.
- Box on the content edges, content inset 12px. No hover on phones.

Levels: page title 34/700 > `GroupHeader` (13/600 uppercase, muted count, hairline rule, optional
`ghost` `sm` actions) > row title 15/600 (16 on phones) > meta 13. Groups 32px apart, group header 8px above rows,
media row lines 2px apart.

### Open now

Compact list (`CompactRow`, 48px at every width): `SiteIcon` (20px favicon, initial fallback),
title (14/500, one line, no site name), muted `host · open 3 d`. Full address is the tooltip and
what Copy copies.

- Saved tab adds `CompactRowThumb` (64×36, from `sm`) and a `Saved` mark linking to the link
  (api reports saved tabs by canonical url).
- Time: `open 12 min` from `openedAt`, else `active 5 min ago` from `lastAccessed`, else none;
  counts up once a minute.
- Groups: per device (`Zen on Work laptop · 11 tabs · synced just now`), browser order, then
  **Stale** (all devices, open over 7 days, oldest first, naming device). Extra windows or spaces
  get a `CompactRowLabel` (`Window 2 · 4 tabs`). Headers: sticky `GroupHeader` at
  `--app-bar-height`, `collapsible`. Stale has `Save all` and `Done all n` (save as done and close,
  after confirm).
- Live: new tabs appear, closed fade out in place (`CompactRow leaving`, 300 ms), later rows slide
  (transform); CLS ≤ 0.01 (`check:live-updates`). A tab closed or done here goes at once.
- Summary line: `23 tabs open · 6 older than a week`. No chart.
- Row actions (`ghost` `sm`, at the end): Save, Copy link, Open here, menu with Done and Close on
  the device. Shown on pointer, keyboard focus, selected row; height stays. Phones: left swipe,
  icons only.
- Bulk: `Select` (or X, or held finger) turns icons into `CheckToggle`; picked tabs saved in one
  request from an `ActionBar`.
- Filter: compact field (`sm`, 288px) by title, address, device.
- Keys: ↑/↓ select, ↵ open, S save, C copy link, X pick, E done, W close on device. No page keys
  while a menu or dialog is open (an open `[role=menu]` reports `modal`).
- Silent device: tabs stay under its header with a `Notice` (`CloudOff`, "Zen on Home desktop
  hasn't reported since 9 Jun. Its tabs may be out of date.", `Reconnect` to the extension guide);
  never Stale; Done and Close off.
- Close on device is undoable: tab leaves at once, toast `Undo` (`ToastMessage.action`) waits 5 s
  before sending.
- No windows or workspaces from the api yet: groups stop at the device.

### Link page (`/links/<id>`)

Column max 768px.

- **Back** (`secondary` `sm`): history back (`Inbox` or `Results`); opened directly, links to Inbox.
- **Hero** (`MediaHero`): preview (radius 12) or cover, 16:9, at most `min(70vh, 640px)`. Other
  shapes whole over the blurred copy. Video of known shape (Short 9:16) reserves it, plays in a
  centred frame. YouTube: 44px play button; press (or the preview) swaps in
  `youtube-nocookie.com/embed/<id>`; no `<iframe>` before. The app sets no CSP.
- One quiet outline badge above the title (`Video · New`).
- Title `h1` 28/700 (`text-title`), three lines max; `MetaLine` (host · channel · `saved 3d ago` · device); the
  page's one `primary`, **Open** (new tab).
- Summary: `text-prose`, max 65ch. Tags: chips opening the Inbox filtered by tag.
- Seen is automatic: opening the page, Open, or opening from an Inbox row marks new as seen
  (extension popup and MCP `get_link` do not).
- `Done` (`secondary` `sm`, key `E`, alias `D`): out of the Inbox, toast with Undo; on a done link
  `Not done` (back as seen). **Delete**: `destructive`, last, asks first.
- `Details`: closed `Disclosure`: saved date, language, URL, canonical URL if different, each with
  a copy button.
- Phone: hero edge to edge, no radius; Open full width; Done in a fixed bottom `ActionBar` (56px,
  `AppMain` pads).

### Post page

`PostCard` (max 576px, a grouped card: radius 18, quaternary fill, no border) replaces the hero.

- Header `PostByline`: 40px round picture, name 15/600 + verified mark, @handle · day (name opens
  profile). `Replying to @handle`, muted 13.
- `PostText`: 16/1.6 with line breaks; links (short form, opens the expanded address), mentions,
  hashtags, cashtags are accent links in a new tab. A long post says it is the beginning.
- `PostMedia`, one box, radius 12: 1 item; 2 side by side; 3 as one tall and two small; 4 as 2×2;
  2px gaps, 16:9. A single item shows whole (X's shape, 16:9 if unknown, 3:1 at the widest, max
  `min(70vh, 640px)`) over the blurred copy; grid cells crop from the upper third. Photo opens
  `PostLightbox` (90% black, counter, Previous/Next also ← →, Close, Esc, click outside). Video:
  poster and 44px play button; press swaps in the player (mp4 with controls; GIF loops silently).
- Quoted post: nested card (24px picture, name and @handle one line, words 14, media max 16:9; name
  opens the quote on X).
- Last line (`MetaLine`): time · day · replies · likes, as given.
- Below: `Post · New` badge, meta line, **Open on X** (`primary`) and **Copy text** (`secondary`,
  share width on phones). The link's title is the `h1` for screen readers only. Summary shows only
  if not the post's own words. Then tags, actions, Details, Delete.
- Privacy: images lazy, `no-referrer`. `<video>` has no such attribute, so the player is a frame
  whose document sets `no-referrer` (`PostMediaItems.playerDocument`), created on press, sandboxed
  `allow-scripts` without `allow-same-origin` (opaque origin). X's video host refuses requests
  naming another site, so this also makes it play.
- Unreadable post: `Post unavailable`, says the link is kept; URL, Open on X and actions stay.

### Rows

`ListRow` (Settings devices and tokens, Start saving, recent searches): `leading` · `title` ·
`meta` · `trailing` on a 36px title line, then extra lines and, while selected, the action bar.
Single-line row 52px. Phones: meta wraps under the title. Text and trailing controls on the content
edge; box reaches 12px past.

### Data graphics

No page has a chart; counts are in the subtitle. A future graphic needs real data and spread,
legend beside it, `role="img"` with `aria-label`, mono 12px labels, neutral marks.

### Search

One field in the app header on every page; `⌘K` / `Ctrl+K` and `/` focus, `esc` clears and leaves.
It also saves a link: "Search or paste a link".

- One URL alone is a link (`@seelater/web-search/link-query`: scheme, or dotted name ending in letters,
  or port; no spaces); anything else searches. After typing pauses the field and Inbox look it up
  (`GET /links?url=`); until it answers nothing new shows.
  - Saved: Inbox shows that link alone under `Saved Mar 4, 2026`; field offers "<title> · Already
    saved"; `↵` opens it.
  - Not saved: field offers "+ Save example.com/post" (`↵`); Inbox searches the text. `↵` saves:
    field clears, pending row shows, link selected on arrival. Failure removes the row, restores the
    field, says so under it (`role="alert"`). `↵` before the lookup answers waits; a second does
    nothing.
  - Field is a `combobox` with an `option` listbox (`aria-activedescendant`).
- Typing: query goes to `/links?q=…` after 300 ms; the Inbox list becomes ranked results (same rows,
  actions, keys), terms marked in accent (`MatchMark` `tone="signal"`, not in `Meaning` mode). From
  another page the first query opens the Inbox; clearing restores the feed.
- One line over results: `12 results for “query” · Hybrid ▾` (`plain` `FilterMenu`: Hybrid ·
  Meaning · Keywords) with `Type`, `Device`, `Date` menus. A clicked tag is one chip that clears it.
  Phones: `ScrollRow`.
- URL holds `q`, `mode`, `device`, `range` next to `type` and `tag`. One search is one history entry
  (starting adds; refining or clearing replaces). `/search?q=…` redirects to `/links?q=…`.
- No jump between queries: header and line stay, last results stay (`aria-busy`); skeleton only for
  a first answer over 150 ms.
- Recent searches (last 6 of 8 kept) under the focused empty field (`FieldPopup`): click or
  `↑`/`↓` + `↵`, removable. `localStorage` via `@seelater/web-platform/recent-searches`, never sent to
  the api. Remembered on `↵` or opening a result.
- `↵` or `↓` hands keys to results: `↑`/`↓` select, `↵` opens, `S` / `D` / `E` as in the Inbox.

### Settings

From the account menu; `/settings/<section>`:

1. **Account**: name, role, today's AI summaries (capped users), **Sign-in methods** (passkeys,
   linked Google).
2. **Devices & connections** (`?guide=iphone` opens a guide in place): one row per source (iPhone /
   iPad, Zen, Mac, Claude) with status, then devices with New token. Silent device: `Not reporting
   since 9 Jun` in signal color, Reconnect, Remove (confirm). `/connect/extension?code=…` is the
   extension's approve page.
3. **Members** (owner): people and invite links. A member's address leads to `/settings`.
4. **Developer**: every API token, Revoke.

From `sm`: header over `<SectionNav>` (192px) with the section beside it; `/settings` shows the
first. Phones: `/settings` is the list alone (chevron rows); a section has **All settings**
(`secondary` `sm`) and `PageHeader`'s `phoneTitle`. Owner-only items keep their place until the
role is known.

Redirects: `/connect`, `/connect?guide=…`, `/settings?guide=…`, `/settings#connections` to Devices &
connections; `/settings#security`, `/settings?signin=…` to Account. Theme lives in the header
(`ThemeSwitch`), not in Settings.

### App header

One row, 56px, sticky, hairline below, 960px max, same side padding as `<main>`.

- Left: `<Wordmark>` (28px Well mark and `seelater`), text tabs (Inbox, Open now), the
  active one on a 32px capsule (sunken fill).
- Right, before the account button: `<AppBarSearch>` (`sm` `SearchField`, `⌘K` keycap), 300px, 480px
  (or what is left) focused, growing left. The only Search entry.
- Tabs answer at once: code and first data load when idle; pointer, finger or focus re-requests data
  older than 1.5 s (`ApiAtoms.prefetch`, `preload`/`prefetch` of the feature's `./routes` via
  `src/app-prefetch.ts`). A visited tab paints from cache in the first frame and refreshes behind
  it, no skeleton; marked from the click; keeps its scroll unless opened at another address.
  `pnpm --filter @seelater/web check:tab-switch`: under 100 ms click to painted rows, no skeleton,
  refresh behind, scroll kept.
- Before the account button: `<ThemeSwitch>` (`@seelater/web-ui/theme-switch`), System / Light /
  Dark as icons (monitor, sun, moon) in a 32px capsule radio group; arrows, Home, End move and
  choose. The same control, size and look as on the landing, and on sign-in pages at the top
  right (`app-layout.vue`).
- Far right: account menu button (initial on a round avatar): signed-in user, **Settings**,
  language (radio items, each named in itself), sync status, Sign out. Same on phones. 8px accent
  dot only when offline.
- Every icon-only control has `aria-label` and `title`.

### Loading states

Nothing moves when data arrives.

- Skeleton is the real layout with placeholders: `<MediaRowSkeleton>`, `<CompactRowSkeleton>`,
  `<ListRowSkeleton>`, `<GroupHeader placeholder>` (with `collapsible` where the real one has it),
  `<Skeleton>` otherwise. Same containers and gaps.
- Shows after 150 ms, stays at least 300 ms (`useDelayedLoading`). Cached data shows at once.
- A page's frame is identical in every state (loading, loaded, empty, failed): header keeps counts
  line and action; Inbox keeps filters over the first-run card; empty and error states stand where
  the list does; Settings sections hold their rows' place.
- Images are sized before load; a shape known only after load changes how the picture sits, never
  the box.
- Where the skeleton can't know the data (tab count, title lines), content replaces it in one frame.
- One look on every platform: bars are capsules in `--skeleton` (iOS `tertiarySystemFill`), a plain
  soft tile for covers with the real radius, widths varied per row by `lane` and `index`, one
  `skeleton-breathe` pulse (1.6 s ease-in-out, opacity 1 to 0.5), still under reduced motion. Content
  fades in over 200 ms (`content-in`, via `useRevealed`); remote pictures fade in on load (`image-in`).

`pnpm --filter @seelater/web check:loading` (after a build; CI job `layout-audit`) opens Inbox, Open
now, a link page and Settings sections with an api answering in 800 ms, at 1440 and 390, and fails
when a skeleton part is over 1px off the box of what replaces it or CLS is over 0.01 (first-run
too). `--screenshots` writes `docs/screenshots/loading-<page>-<width>-skeleton.png` and
`-loaded.png`.

### Phone (< 640px)

- No horizontal scroll at 390px.
- Nav is a bottom bar of the same text tabs above the home indicator
  (`env(safe-area-inset-bottom)`); `<main>` pads.
- Header: wordmark and account button; search takes a full-width line under them, no `⌘K` keycap.
- Shortcut footers hidden. A chip row stays one line and scrolls to the screen edge.

### Screenshots

`pnpm --filter @seelater/web screenshots` boots the api under `alchemy dev` (stage `screenshots`, no
credentials), seeds synthetic data and a session via dev-only `/_smoke/seed` and `/_smoke/session`,
runs Vite against it and captures every page in dark and light at 1440×900 and 390×844 into
[`docs/screenshots/`](screenshots/): Inbox states, app header, Open now states, `/save`, link pages
(`link-youtube`, `link-article`, `link-cover`), posts (`post-*`, `inbox-posts`), account menu,
Settings (list, each section, each guide), extension approve page, Login, `/_ui`. Inbox, Open now
and Settings are also captured first-run (`inbox-empty-light-desktop.png`). Viewport grows to the
page height; pages cut at 2000px except `/_ui`. Fails when a page scrolls sideways or a button has
no accessible name. Chromium needs system libraries once per machine
(`pnpm --filter @seelater/web exec playwright install-deps chromium`).

### Covers

`<CoverArt>` (`web-ui/src/cover/`) draws every picture: `cover-layout.ts` is the table (photo fills, card
whole at 6% inset on its edge colour, logo at 60/40/30%), `<CoverWell>` replaces a missing or rejected
picture (under 200 px wide, wider than 3:1, failed load) with the turned steps, seeded by host. Never a
letter. GitHub rows show the owner's avatar. Tokens `--well*` are the same in both themes.

### Motion

All behind `prefers-reduced-motion` (fades only when reduced). Sink into the well (`.well-sink`, `.well-settle`:
steps scale down, a copper core flashes, 350 ms, `cubic-bezier(0.32, 0.72, 0, 1)`) on Done; list drop (8 px and
fade, 200 ms) when the user opens a group or changes the grouping; count roll on Today's "n of 3 read"; a
view transition (`cover`) from a link row to its page; the sign-in rings. Nothing moves when data arrives.

### Logo

The **Well**: dark tactile squircle, three steps sinking toward a glowing orange core, each turned
7° further clockwise, beside the wordmark `SeeLater` (system font 600, letter-spacing -0.02em). Dark in both
themes.

- Sources: `packages/web/ui/src/logo/seelater-mark.svg` (full) and `seelater-mark-sm.svg` (two steps 12°
  apart and the core, for 32 and 16 px). Ids use different prefixes (`seelater-well-…`,
  `seelater-well-sm-…`) so both inline in one page.
- Web: `<LogoMark>` (`<img>`; `sm` 28 and `md` 44 use the small mark, `lg` 96 the full one),
  `<Wordmark>` (`md` app bar, `xl` login).
- Rasters are generated: `pnpm --filter @seelater/web icons` (`apps/web/scripts/brand-icons.ts`)
  writes `favicon.svg`, 32/16 favicons, 180px `apple-touch-icon`, 192/512 manifest icons (+
  maskable 512), `docs/screenshots/brand-icons.png`, iPhone `AppIcon` (1024px) and `AppMark` in
  `SeeLaterUI` (512px). `pnpm --filter @seelater/extension icons` writes the extension's icons.
- Copies (contexts share no code): extension (`packages/extension/popup/src/`), MCP sign-in pages
  (`packages/mcp/auth/src/seelater-mark.ts`), landing (`apps/landing`: favicon, header). After changing
  a mark, update the copies and run both scripts.

## Layout audit

`pnpm --filter @seelater/web audit:layout` (CI job `layout-audit`) builds the app, serves it with
`vite preview` and opens each page in headless Chromium, light theme, at 1440 and 390: Inbox, Open
now, Settings → Devices (seeded and first-run), Settings list and sections, selected-row, picking,
long-list, two-device and silent-device states, Inbox searching, recent searches, each guide,
extension approve page, `/save`, link pages (YouTube, article with image, no image, Short, portrait
image), every post kind, Login. The api is answered in the browser from synthetic fixtures
(`packages/web/checks/src/fixtures/layout-fixtures.ts`, `preview-images.ts`). Checks per page:

- every visible `button`, `input` (field box), `[role=tab]`, `[role=menuitem]`, `[role=radio]` and
  `a[data-row]` is 32, 36 or 44 tall, hit area at least 44 on phones (a media row's title: hit area
  only; a tag chip is not a control);
- controls on one row share height and vertical centre;
- every page-level block starts on the content edge (±0.5px), trailing controls end on it, rows in a
  card share one edge, every line of a row starts where its title does (phones: a media row's tags
  and action bar run under the preview, exempt); a media row is measured by its box (or content
  where the background reaches past the edges), a `ScrollRow` by its content box, a full-screen
  `MediaHero` counts as on the edges;
- every media row is the same height (±1px) except the selected one; every compact row 48px;
- `MediaHero` and `PostMedia` never taller than the window minus the header;
- every vertical gap between page-level blocks is on the spacing scale;
- text is mono only in keys and the device code.
- an empty field's placeholder fits the field, uncut (`SEELATER_CHECK_LOCALE=ru` or `pl` checks the
  other catalogs).

It prints violations and exits 1 on any. Rules: plain functions in `@seelater/web-checks`
(`src/layout-audit/layout-audit-rules.ts`, tests `test/layout-audit-rules.test.ts`), measured by
`src/layout-audit/layout-audit-probe.ts`. Chromium needs
`pnpm --filter @seelater/web exec playwright install --with-deps chromium`.

## In code

| Spec | CSS variable | Tailwind |
|---|---|---|
| background | `--background` | `bg-background` |
| surface | `--surface` | `bg-surface` (also `card`, `popover`) |
| foreground | `--foreground` | `text-foreground` |
| muted-foreground | `--muted-foreground` | `text-muted-foreground` |
| hairline / row hairline | `--hairline` / `--hairline-row` | `border-hairline`, `border-hairline-row` |
| accent | `--signal` | `text-signal`, `bg-signal`, `fill-signal` |
| raised, primary, sunken, pressed, key, row-selected | `--raised-*`, `--key-primary-*`, `--sunken*`, `--pressed*`, `--key-*`, `--row-selected-*` | `tactile-raised`, `tactile-primary`, `tactile-sunken`, `tactile-pressed`, `tactile-key`, `tactile-row-selected` |
| link | `--link-underline` | `link-underline` |
| system UI / mono | `--font-sans` / `--font-mono` (`--sl-font-*`) | `font-sans` (default), `font-mono` |

- Accent is `signal` in code (shadcn's `accent` is the neutral hover surface). `primary`,
  `secondary`, `muted`, `border`, `input`, `ring` alias the tokens above.
- `rounded-md` and `rounded-lg` alias `rounded-control`; `rounded-xl` aliases `rounded-surface`;
  `rounded-pill` is `--sl-radius-control`.
- Theme: `@seelater/web-platform/theme` keeps `system` | `light` | `dark` (default `system`) in the
  platform `KeyValueStore` (`stash:theme`), sets `data-theme` and the `dark` class on `<html>`,
  follows `prefers-color-scheme` on `system`. The inline script in `apps/web/index.html` does the
  same before the first paint (the one exception to the platform rule). A switch is one
  view-transition crossfade of `--sl-duration-theme` (180 ms); none under reduced motion.

### Components

| Spec | `@seelater/web-ui` export |
|---|---|
| Button (`raised`, `primary`, `ghost`) | `button`, `button-variants` |
| SegmentedControl | `segmented-control` (radio group; arrows, Home, End) |
| ToggleChip | `toggle-chip` (`v-model:pressed`, `size`) |
| FilterMenu | `filter-menu` (`label`, `options`, `v-model`, `""` = Any, `size`) |
| Input / SearchField | `input`, `search-field` (`size`; `shortcut` adds `Kbd`) |
| Kbd | `kbd` |
| SectionNav | `section-nav` (`label`), `section-nav-item` (`href`, `active`, `placeholder`) |
| ListRow | `list-row` (slots `leading`, `title`, `meta`, `trailing`, extra, `#actions` while `selected`), `list-row-title` |
| CompactRow | `compact-row` (48px; slots `leading`, `title`, `meta`, `trailing`, `actions`: on pointer, focus, `selected` or `revealed`; emits `update:revealed` on swipe, `hold`), `compact-row-title`, `compact-row-thumb`, `compact-row-skeleton`, `site-icon`, `check-toggle` (16px box in 32px target, `v-model:checked`, `label`) |
| MediaRow | `media-row` (fixed height; slots `thumb`, `title`, `meta`, `summary`, `tags`, `#actions` while `selected`; `unread`), `media-row-title` (15/600, 16 on phones; whole row is target unless `:stretch="false"`), `site-title`, `tag-line`, `media-thumb` (16:9; cover from `url`; `video`), `site-cover`, `tag-chip` (24px); `text-row-title` |
| MediaHero | `media-hero` (`src`, `url`, `embed`, `title`, `aspect`): max `min(70vh, 640px)`, play button loads player on demand |
| MediaFit | `media-fit` (`src`, `aspect`, `box`, `fit`; default slot drawn in the picture's frame), `media-shape` (ratios, 1.3–2.1 limits, height cap); used by `media-thumb`, `media-hero`, `post-media`; never an `<img>` with its own `object-fit` |
| Post | `post-card` (`nested`), `post-byline` (`row` / `card` / `quote`; `meta` slot; `href`), `post-text` (`prose` / `body`; `post-text-parts`), `post-media` (`compact`; `post-media-items`), `avatar` (16 / 24 / 40 / 48); `media-row` `meta-first`, `media-row-title` `:lines="2"`, `media-thumb` `avatar` |
| MetaLine | `meta-line` |
| Notice | `notice` (slots `icon`, default, `action`): a grouped card, one `ghost` `sm` action |
| ActionBar | `action-bar` (`label`): an item's actions; bottom bar on phones |
| ScrollRow | `scroll-row`: wraps from `sm`, one scrolling line on phones, runs off both screen edges |
| GroupHeader | `group-header` (`title`, `count`, `meta`, `#actions`; `collapsible` with `v-model:open`; `sticky`) |
| MatchMark | `match-mark` (`tone`: `surface` on muted text, `signal` on full-contrast text) |
| Card | `card` (grouped as iOS: quaternary fill `bg-grouped`, radius 18 `rounded-card`, no border; `variant="feature"`: radius 28 `rounded-feature`, 20 inside, for a card that introduces something, e.g. the Claude card), `card-header`, `card-title`, … |
| Avatar | `avatar-button` |
| App shell | `app-frame`, `app-bar`, `app-bar-search`, `app-main`, `nav-bar`, `nav-tab`, `wordmark` (`md`, `xl`), `logo-mark` (`sm` 28, `md` 44, `lg` 96), `centered-screen` |
| PageHeader | `page-header` (`title`, `subtitle`, `#actions`) |
| SectionHeader | `section-header` (`title`, `count`, `#actions`) |
| Link | `text-link` |
| Menu | `dropdown-menu*`, with `dropdown-menu-radio-group` / `-radio-item` for a choice |
