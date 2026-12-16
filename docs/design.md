# Stash tactile: design system

The web app's look. Code: `packages/web/ui` (`@stash/web-ui`: `src/styles.css`, components), theme
switch in `@stash/web-platform/theme`. In dev, `/_ui` shows every primitive in every size and state.

Keyboard-first, quiet chrome, data over decoration. Hierarchy from spacing and hairline dividers,
not cards or badges. No glow, glass, gradient washes, emoji or explainer copy: UI text is labels
and data. Fonts: Geist (UI) and Geist Mono (keys, device code, chart axis labels), self-hosted via
`@fontsource-variable/*`, no CDN.

## Tokens

One control language for every interactive element. These win over everything below. They live in
`packages/web/ui/src/styles.css` and `src/control/control-variants.ts`; the layout audit fails CI
on drift.

| Token | Value | Tailwind |
|---|---|---|
| Control height | **sm 32 · md 36 · lg 44** | `h-control-sm` · `h-control-md` · `h-control-lg` |
| Phone hit area | every tappable control at least 44 tall, without looking different | `hit-area` (invisible `::after` below `sm`) |
| Radius | **8** controls · **12** surfaces (cards, menus, dialogs, toasts) · full for the avatar only | `rounded-control` · `rounded-surface` |
| Surface | `raised` (button, segmented thumb, menu trigger, chip on) · `primary` (one per screen) · `sunken` (input, search, segmented track, chip off) · `ghost` (row and toolbar actions); one 1px border, one focus ring | `controlSurfaces` |
| Text | title 28/600 · **label 14/500** · **body 14/400** · **meta 13/400** muted, sans; reading text 16/1.6 | `text-title` · `text-label` · `text-body` · `text-meta` · `text-prose` |
| Mono | only keys (`Kbd`), device code, chart axis labels, read-only copyable values (`<Input mono>`) | `font-mono` |
| Guides | numbered steps (`StepList`, `Step`) and a quiet `Disclosure` for advanced options | `@stash/web-ui/step-list`, `/step`, `/disclosure` |
| Spacing | only 4 · 8 · 12 · 16 · 24 · 32 · 48 | `1 · 2 · 3 · 4 · 6 · 8 · 12` |
| Content edge | header, section headers, rows, cards, empty states share one left and right x; `ListRow` reaches 12px past the edges for its background only; a `MediaRow`'s box sits on the edges, content 12px inside | |

- Row titles are not underlined: the title is the row's target (`ListRowTitle`, `data-row`).
  `TextLink` is for links in prose.
- Row and section actions are `ghost` or `secondary` at `sm`. One `primary` per screen. One group
  uses one verb style.
- Sizes by place: a page's primary field and button `md`; filter bars, row and section actions
  `sm`; Search's main field and the login actions `lg`.
- Feature code (`packages/web/{links,search,open-tabs,settings,auth}`, `apps/web`) uses layout
  utilities only (flex, grid, gap on the scale, widths, overflow, breakpoint visibility) plus
  text roles and colors. `apps/web/smoke/feature-classes.test.ts` fails on heights, padding,
  margins, radii, borders, backgrounds, fonts or text sizes. Anything more becomes a kit component.
- The extension's `packages/extension/popup/src/tokens.css` is a hand-kept copy of the color and
  surface tokens (dark under `prefers-color-scheme`). Change a value here, change it there.

## Colors

| token | dark | light |
|---|---|---|
| background | `#0c0c0d` | `#f7f7f8` |
| surface | `#18181a` | `#ffffff` |
| foreground | `#ededed` | `#111113` |
| muted-foreground | `#8f8f8f` | `#6b6b70` |
| hairline (row) | `#1f1f21` (`#161618`) | `#e4e4e7` (`#ededf0`) |
| accent (stale, unread, match; never decoration) | `#ff8a3d` | `#c2570c` |
| destructive | `#ff6b6b` | `#c42b2b` |

Tactile primitives (`raised`, `primary`, `sunken`, `pressed`, `key`, `row-selected`, `link`) are
defined per theme in `styles.css` (`:root` light, `.dark` dark); in light the primary button is a
dark key. Overlays: dialog and menu `rgba(0,0,0,.3)` light, `.6` dark. Focus: 2px ring in the
foreground at 40%, never removed.

`packages/web/ui/test/contrast.test.ts` requires ≥4.5:1 for every text/background token pair in
both themes and ≥3:1 for the accent as a mark. The light accent is 4.2:1, so it marks (ticks, dots,
bars) and is not body text. Keep color tokens as `#rrggbb` so the test can read them.

## Layout

### Spacing and page

| px | use |
|---|---|
| 4 | title and subtitle, icon and label in a control |
| 8 | chips and buttons in a row |
| 12 | row padding, section header to first row |
| 16 | side padding on phones |
| 24 | between sections (`gap-6`), side padding from `sm` |
| 32 | top of content under the header |
| 48 | page header to content, empty and error states |

Page content is at most **960px**, centred, same width as the header. Mono only where "Tokens" says.

### Page header

`<PageHeader>` (`@stash/web-ui/page-header`): the page's only `h1` (28/600) and one muted line
(`6 unread · 30 saved in 30 days`). The line keeps its place while empty (`subtitle=""`), so the
header is one height in every state. The page's primary action goes in `#actions` (Open now: Add
device; Inbox, Settings: none). Sections use `<SectionHeader>` (14/500). `PageHeader` has its own
24px bottom margin.

### Control hierarchy

| Control | Look |
|---|---|
| Navigation | plain text tabs |
| Primary action | `primary`, at most one per screen |
| Real actions | `raised` |
| Row and section actions | `ghost` or `secondary`, `sm` |
| View switch | `SegmentedControl`, `sm` in filter bars |
| One-of-many filter | `FilterMenu` (`Type: Any ▾`), `sm` |
| Toggle filters | `ToggleChip`, `sm` |

A filter bar is one row of `sm` controls on one centre line.

### Media rows

Links (Inbox, Search, `/save` result) are `MediaRow`s.

- Every row of a list is one height: 114px from `sm` up, 120px on phones (88px without a tags
  line). Nothing wraps or grows; an empty line keeps its place. Only the selected row is taller,
  by its action bar.
- Preview: 16:9, 160×90 (110×62 on phones), radius 8, the link's `imageUrl`, lazy,
  `referrerpolicy="no-referrer"`. Video: a play mark. A YouTube link without `imageUrl` uses
  `i.ytimg.com/vi/<id>/hqdefault.jpg`.
- `MediaFit`: a picture with ratio 1.3 to 2.1 fills the box, anchored to its upper third
  (`object-position: 50% 30%`). Any other shape is shown whole over a blurred, darkened copy
  (a second `<img>`, CSS blur). The shape comes from the post's media size, else is measured on
  load; the box never changes.
- No image, or it fails: a generated cover (`MediaThumb`, `.media-cover`): gradient in a hue from
  a hash of the host, the site's favicon (28px, 20px on phones; `/favicon.ico` of the page's
  origin, lazy, no referrer), the host below; the site's initial if the favicon fails. A non-web
  URL keeps the neutral tile with an initial.
- Title 15/600 (`text-row-title`), one line with ellipsis (two on phones), accent dot while new,
  full title in `title`. Shown without the site's own name (`@stash/web-ui/site-title`); the stored
  title keeps it. It is the row's target (hit area is the whole row; other links sit above it).
- One meta line, muted 13: host · channel or author · age · device (device hidden on phones). Only
  the author shortens. A link being enriched ends the line with `summarizing…` on phones.
- Summary: one line, from `sm` up. Tags: 24px chips on one line (`TagLine`), three at most, then
  `+n`; on phones under the preview, across the row.
- A post on X (`MediaRow meta-first`): meta line first, starting with `PostByline` (16px round
  picture, name, verified mark, @handle which shortens first), then age and device, unread dot on
  this line; then the post's own words in two lines (`MediaRowTitle :lines="2"`, 14/20). Preview
  is the first photo or the video poster; without media the author's picture (48px round, 36 on
  phones) on the generated cover. Unreadable post: an ordinary row saying `Post unavailable`.
- The row's box sits on the content edges; content is inset 12px. No hover on phones.

Levels: page title 28/600 > `GroupHeader` (13/600 uppercase, muted count, hairline rule, optional
`ghost` `sm` actions) > row title 15/600 > meta 13. Groups 32px apart, a group header 8px above its
rows, lines of a media row 2px apart.

### Open now

A compact list (`CompactRow`, 48px at every width): `SiteIcon` (20px favicon, initial fallback),
title (14/500, one line, without the site's name), muted line `host · open 3 d`. The full address
is the title's tooltip and what Copy copies.

- A saved tab adds `CompactRowThumb` (64×36, from `sm` up) and a `Saved` mark linking to the
  link's page. The api says which tabs are saved (by canonical url).
- Time: `open 12 min` from the browser's `openedAt`, else `active 5 min ago` from `lastAccessed`,
  else nothing. Counts up once a minute.
- Groups: one per device (`Zen on Work laptop · 11 tabs · synced just now`), tabs in browser
  order, then **Stale** (all devices' tabs open over 7 days, oldest first, each naming its device).
  Extra windows or spaces get a `CompactRowLabel` (`Window 2 · 4 tabs`); the first has none.
  Headers are sticky `GroupHeader`s at `--app-bar-height` and `collapsible`. Stale has `Save all`
  and `Done all n` (save as done and close, after a confirm).
- Live: devices report on every tab change and the stream brings `tabs.updated`: new tabs appear,
  closed ones fade out in place (`CompactRow leaving`, 300 ms), later rows slide (transform), so
  CLS ≤ 0.01 (`check:live-updates`). A tab closed or done from this page goes at once.
- The line under the title is the summary: `23 tabs open · 6 older than a week`. No chart.
- Row actions (`ghost` `sm`, at the end): Save (tab stays open), Copy link, Open here, a menu with
  Done and Close on the device. Shown under the pointer, with keyboard focus, on the selected row;
  the row keeps its height. On phones a left swipe reveals them (icons only).
- Bulk: `Select` (or X, or a held finger) turns icons into checkboxes (`CheckToggle`); picked tabs
  are saved in one request from an `ActionBar`.
- Filter: compact field (`sm`, 288px) over the list by title, address, device.
- Keys: ↑/↓ select, ↵ open, S save, C copy link, X pick, E done, W close on device. While a menu or
  dialog is open the page takes no keys (the platform reports an open `[role=menu]` as `modal`).
- Silent device (api says it stopped reporting): keeps its tabs under its header with a `Notice`
  (`CloudOff`, "Zen on Home desktop hasn't reported since 9 Jun. Its tabs may be out of date.",
  `Reconnect` to the extension guide). Its tabs are never Stale; Done and Close on device are off.
- Close on device is undoable: the tab leaves at once, a toast (`Undo`, `ToastMessage.action`)
  waits 5 s before the command is sent.
- The api reports no windows or workspaces yet, so groups stop at the device.

### Link page (`/links/<id>`)

Column at most 768px.

- **Back** (`secondary` `sm`): steps back in history (`Inbox` or `Results`), so filters, search
  and scroll return; opened directly, it links to the Inbox.
- **Hero** (`MediaHero`): preview image (radius 12) or the generated cover, 16:9, at most
  `min(70vh, 640px)` tall. Other shapes show whole over the blurred copy. A video of known shape
  (a Short is 9:16) reserves it and plays in a centred frame. A YouTube link has a 44px play
  button; pressing it or the preview swaps in `youtube-nocookie.com/embed/<id>`. The `<iframe>`
  does not exist before the press. The app sets no CSP.
- One quiet outline badge above the title (`Video · New`).
- Title: `h1` 28/600, three lines at most. Under it `MetaLine` (host · channel · `saved 3d ago` ·
  device) and the page's one `primary`, **Open** (new tab).
- Summary: `text-prose`, at most 65ch. Tags: chips opening the Inbox filtered by the tag.
- Seen is automatic: opening the page, pressing Open, or opening from an Inbox row marks a new
  link seen. No button. (Extension popup and MCP `get_link` do not.)
- `Done` (`secondary` `sm`, key `E`, alias `D`): takes the link out of the Inbox, toast with Undo;
  on a done link it is `Not done` (back as seen). **Delete**: `destructive`, at the end, asks first.
- `Details`: closed `Disclosure`: saved date, language, URL, canonical URL if different, each one
  line with a copy button.
- Phone: hero edge to edge without radius, Open full width, Done a fixed bottom `ActionBar` (56px,
  `AppMain` pads for it).

### Post page

A post on X shows `PostCard` (at most 576px, radius 12, hairline border) in the hero's place.

- Header `PostByline`: 40px round picture, name 15/600 with verified mark, @handle · day (the name
  opens the profile). `Replying to @handle` for a reply, muted 13.
- `PostText`: 16/1.6 with line breaks; links (short form, opening the expanded address), mentions,
  hashtags and cashtags are accent links in a new tab. A long post says it is the beginning.
- `PostMedia` in one box, radius 12: 1 photo/video, 2 side by side, 3 as one tall and two small, 4
  as 2×2, 2px apart in 16:9. A single item is shown whole (shape from X, 16:9 if no size, 3:1 at
  the widest, at most `min(70vh, 640px)`) over the blurred copy. Grid cells crop from the upper
  third. A photo opens `PostLightbox` (90% black backdrop, counter, Previous/Next also ← →, Close,
  Esc or click outside). A video shows poster and 44px play button; the press swaps in the player
  (mp4 with controls; GIF loops silently).
- Quoted post: nested card (24px picture, name and @handle on one line, words at 14, media at most
  16:9; its name opens the quoted post on X).
- Last line (`MetaLine`): time · day · replies · likes, as far as X gave them.
- Below: the link's usual lines: `Post · New` badge, meta line, **Open on X** (`primary`) and
  **Copy text** (`secondary`; both share the width on phones). The link's title is the `h1` for
  screen readers only. A summary shows only if it is not the post's own words. Then tags, actions,
  Details, Delete.
- Privacy: images lazy with `no-referrer`. `<video>` has no such attribute, so the player is a
  frame whose document sets `no-referrer` (`PostMediaItems.playerDocument`), created on press,
  sandboxed `allow-scripts` (never `allow-same-origin`): opaque origin, cannot reach the app. X's
  video host refuses requests naming another site, so this also makes the video play.
- Unreadable post (deleted, protected, no answer): `Post unavailable`, says the link is kept; URL,
  Open on X and every action stay.

### Rows

Other lists (Settings devices and tokens, Start saving, recent searches) use `ListRow`: `leading` ·
`title` · `meta` · `trailing` on a 36px title line, then extra lines and, while selected, the
action bar. A single-line row is 52px. On phones meta wraps under the title. Text starts and
trailing controls end on the content edge; the box reaches 12px past both.

### Data graphics

No page has a chart. Counts are in the page subtitle. A future graphic renders only with real data
and spread, legend beside it, `role="img"` with an `aria-label`, mono 12px labels, neutral marks.

### Search

An input, not a page: one field in the app header on every page. `⌘K` / `Ctrl+K` and `/` focus it;
`esc` clears and leaves. The same field saves a link: "Search or paste a link".

- One URL alone is a link (`@stash/web-search/link-query`: a scheme, or a dotted name ending in
  letters, or a port; no spaces). Words, several URLs, or a URL among words search. After typing
  pauses, the field and Inbox look it up (`GET /links?url=`); until it answers nothing new shows.
  - Saved: the Inbox shows that link alone under a `Saved Mar 4, 2026` line; the field offers
    "<title> · Already saved"; `↵` opens its page.
  - Not saved: the field offers "+ Save example.com/post" (`↵`); the Inbox searches the text.
    `↵` saves: the field clears, the pending row shows, the link is selected on arrival. A failure
    removes the row, restores the field and says so under it (`role="alert"`). `↵` before the lookup
    answers waits for it; a second `↵` does nothing.
  - The field is a `combobox` with an `option` listbox (`aria-activedescendant`).
- Typing filters in place: the query goes to `/links?q=…` after 300 ms and the Inbox list becomes
  ranked results (same rows, actions, keys), terms marked in accent (`MatchMark` `tone="signal"`,
  not in `Meaning` mode). From another page the first query opens the Inbox; clearing restores the
  feed.
- One line over the results: `12 results for “query” · Hybrid ▾` (`plain` `FilterMenu`: Hybrid ·
  Meaning · Keywords) and `Type`, `Device`, `Date` menus inline. A clicked tag becomes one chip
  that clears it. On phones the menus are a `ScrollRow`.
- URL holds `q`, `mode`, `device`, `range` next to the Inbox's `type` and `tag`. A search is one
  history entry (starting adds, refining or clearing replaces). `/search?q=…` redirects to
  `/links?q=…`.
- No jump between queries: header and line stay, last results stay (`aria-busy`) until the next
  answer; a skeleton shows only for a first answer over 150 ms.
- Recent searches (last 6 of 8 kept) under the focused empty field (`FieldPopup`), run with click
  or `↑`/`↓` + `↵`, removable. In `localStorage` through `@stash/web-platform/recent-searches`,
  never sent to the api. Remembered on `↵` or opening a result.
- `↵` or `↓` hands the keys to the results: `↑`/`↓` select, `↵` opens, `S` / `D` / `E` as in the
  Inbox.

### Settings

Opens from the account menu. One address per section, `/settings/<section>`:

1. **Account**: name, role, today's AI summaries (for a user with a daily cap), **Sign-in methods**
   (passkeys, linked Google accounts).
2. **Devices & connections** (`?guide=iphone` opens a guide in place): one row per source (iPhone /
   iPad, Zen, Mac, Claude) with status, then registered devices with New token. A silent device
   says `Not reporting since 9 Jun` in the signal color, with Reconnect and Remove (after a confirm).
   `/connect/extension?code=…` is the extension's approve page.
3. **Members** (owner only): people and invite links. A member's address leads to `/settings`.
4. **Developer**: every API token, with Revoke.

From `sm` up: header over `<SectionNav>` (192px) with the open section beside it; `/settings` shows
the first. On phones `/settings` is the list alone (rows with a chevron); a section has an **All
settings** button (`secondary` `sm`) and `PageHeader`'s `phoneTitle`. A section's own headers name
what they hold (Profile and Sign-in methods, Connections and Devices, People, API tokens). An
owner-only item keeps its place until the role is known.

Old addresses redirect: `/connect`, `/connect?guide=…`, `/settings?guide=…`, `/settings#connections`
to Devices & connections; `/settings#security`, `/settings?signin=…` (Google callback) to Account.
The theme lives in the account menu only.

### App header

One row, 960px max and same side padding as `<main>`, 56px, sticky, hairline below.

- Left: `<Wordmark>` (28px Well mark and `stash`), then plain text tabs (Inbox, Open now), 2px
  underline on the active one.
- Right, before the account button: `<AppBarSearch>` (`sm` `SearchField`, `⌘K` keycap), 300px, 480px
  (or what is left) while focused, growing left so nav and account never move. The only Search entry.
- Tabs answer at once: code and first data load when idle (one read per tab); pointer, finger or
  focus on a tab re-requests data older than 1.5 s (`ApiAtoms.prefetch`, `preload`/`prefetch` of the
  feature's `./routes` through `src/app-prefetch.ts`). A visited tab paints from cache in the first
  frame and refreshes behind it, with no skeleton; the tab is marked from the click; each tab keeps
  its scroll position unless opened at another address.
  `pnpm --filter @stash/web check:tab-switch` requires under 100 ms from click to painted rows, no
  skeleton, a refresh behind, scroll kept.
- Right: one account menu button (initial on a round avatar): who is signed in, **Settings**, theme
  (System / Light / Dark radio items), sync status, Sign out. Same on phones, where Settings has no
  tab. An 8px accent dot appears only when offline.
- Every icon-only control has an `aria-label` and a `title`.

### Loading states

Nothing moves when data arrives.

- A skeleton is the real layout with placeholder blocks: `<MediaRowSkeleton>`,
  `<CompactRowSkeleton>`, `<ListRowSkeleton>` (the real rows), `<GroupHeader placeholder>` (with
  `collapsible` where the real one has it), `<Skeleton>` shaped like anything else. Same containers
  and gaps as the loaded page.
- Shows after 150 ms, then stays at least 300 ms (`useDelayedLoading`). Cached data shows at once.
- A page's frame is the same in every state (loading, loaded, empty, failed): the header keeps its
  counts line and action; the Inbox keeps its filters over the first-run card; empty and error
  states stand where the list does; Settings sections hold their rows' place; an owner-only item
  keeps its place.
- Images are sized before they load; a picture whose shape is known only after loading changes how
  it sits in the box, never the box.
- The content replaces the skeleton in one frame where the skeleton can't know the data (tab
  count, title lines).

`pnpm --filter @stash/web check:loading` (after a build; CI job `layout-audit`) opens the Inbox,
Open now, a link page and the Settings sections with an api answering in 800 ms, at 1440 and 390
wide, and fails when a skeleton part is over 1px off the box of what replaces it or the page's
CLS is over 0.01 (first-run pages too). `--screenshots` writes
`docs/screenshots/loading-<page>-<width>-skeleton.png` and `-loaded.png`.

### Phone (< 640px)

- No horizontal scroll at 390px.
- Nav is a bottom bar of the same text tabs, fixed above the home indicator
  (`env(safe-area-inset-bottom)`); `<main>` pads for it.
- Header keeps wordmark and account button; the search field takes a full-width line under them,
  without the `⌘K` keycap.
- Keyboard shortcut footers are hidden. A row of chips stays one line and scrolls to the screen
  edge.

### Screenshots

`pnpm --filter @stash/web screenshots` boots the api under `alchemy dev` (stage `screenshots`, no
credentials), seeds synthetic data and a session through the dev-only `/_smoke/seed` and
`/_smoke/session` routes, runs Vite against it and captures every page in dark and light at
1440×900 and 390×844 into [`docs/screenshots/`](screenshots/): Inbox (selected row, searching,
recent searches, a link typed in the field saved and not saved), the app header (rest, focused),
Open now (default, many tabs, two devices, selected, picking), `/save`, link pages
(`link-youtube`, `link-article`, `link-cover`), posts (`post-text`, `-photo`, `-photos`, `-video`,
`-quote`, `-unavailable`, `post-lightbox`, `inbox-posts`), the account menu, Settings (list and each
section, each guide open), the extension approve page, Login, `/_ui`. Inbox, Open now and Settings
are also captured as a first-run user (`inbox-empty-light-desktop.png` and so on). The viewport
grows to the page's height before capture; pages are cut at 2000px except `/_ui`. It fails when
a page scrolls sideways or a button has no accessible name. Chromium needs its system libraries
(`pnpm --filter @stash/web exec playwright install-deps chromium` once per machine).

### Logo

The **Well**: a dark tactile squircle with three steps sinking toward a glowing orange core, each
turned 7° further clockwise, next to the wordmark `stash` (Geist 600, letter-spacing -0.05em). The
mark is dark in both themes.

- Sources: `packages/web/ui/src/logo/stash-mark.svg` (full) and `stash-mark-sm.svg` (two steps 12°
  apart and the core, thick rims, for 32 and 16 px). Each stands alone; ids use different prefixes
  (`stash-well-…`, `stash-well-sm-…`) so both inline in one page.
- Web: `<LogoMark>` (`<img>`; `sm` 28 and `md` 44 use the small mark, `lg` 96 the full one),
  `<Wordmark>` (`md` in the app bar, `xl` on login).
- Rasters are drawn, never exported by hand. `pnpm --filter @stash/web icons`
  (`apps/web/scripts/brand-icons.ts`) writes `favicon.svg`, the 32/16 favicons, the 180px
  `apple-touch-icon`, the 192/512 manifest icons (full mark on an opaque square; plus a maskable
  512), `docs/screenshots/brand-icons.png`, the iPhone `AppIcon` (1024px) and `AppMark` in
  `StashUI` (512px). `pnpm --filter @stash/extension icons` writes the extension's icons (small
  mark 16/32, full 48/96/128).
- Copies (contexts share no code): the extension (`packages/extension/popup/src/`), the MCP sign-in
  pages (inline small mark, `packages/mcp/auth/src/stash-mark.ts`), the landing page
  (`apps/landing`: favicon and header). After changing a mark, update the copies and run both
  scripts.

## Layout audit

`pnpm --filter @stash/web audit:layout` (CI job `layout-audit`) builds the app, serves it with
`vite preview` and opens each page in headless Chromium in the light theme at 1440 and 390 wide:
Inbox, Open now and Settings → Devices (seeded and first-run), the Settings list and sections,
selected-row, picking, long-list, two-device and silent-device states, Inbox searching, recent
searches, each guide, the extension approve page, `/save`, link pages (YouTube video, article with
image, no image, Short, portrait image), every post kind (portrait video, portrait photo, square,
panorama), Login. The api is answered in the browser from synthetic fixtures
(`packages/web/checks/src/fixtures/layout-fixtures.ts`, preview images in `preview-images.ts`), so
nothing is fetched. Checks per page:

- every visible `button`, `input` (field box), `[role=tab]`, `[role=menuitem]`, `[role=radio]` and
  `a[data-row]` is 32, 36 or 44 tall, with a hit area of at least 44 on phones (a media row's title
  is checked for hit area only; a tag chip on a row is not a control);
- controls on one row share height and vertical centre;
- every page-level block starts on the content edge (±0.5px), trailing controls end on it, rows in
  a card share one edge, every line of a row starts where its title does (on phones a media row's
  tags and action bar run under the preview and are exempt); a media row is measured by its box
  (or its content where the background reaches past the edges); a `ScrollRow` by its content box;
  a full-screen `MediaHero` counts as on the edges;
- every media row is the same height (±1px) except the selected one; so is every compact row (48px);
- `MediaHero` and `PostMedia` are never taller than the window minus the header;
- every vertical gap between page-level blocks is on the spacing scale;
- text is mono only in keys and the device code.

It prints a table of violations and exits 1 on any. Rules are plain functions in `@stash/web-checks`
(`src/layout-audit/layout-audit-rules.ts`, tests in `test/layout-audit-rules.test.ts`), measured by
`src/layout-audit/layout-audit-probe.ts`. Chromium needs its system libraries
(`pnpm --filter @stash/web exec playwright install --with-deps chromium`).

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
| Geist / Geist Mono | `--font-sans` / `--font-mono` | `font-sans` (default), `font-mono` |

- The spec's accent is `signal` in code (shadcn's `accent` is the neutral hover surface). Other
  shadcn names (`primary`, `secondary`, `muted`, `border`, `input`, `ring`) alias the tokens above.
- `:focus-visible` gets a 2px outline at 40% foreground from the base layer. Components don't
  remove it.
- `rounded-md` and `rounded-lg` alias `rounded-control`; `rounded-xl` aliases `rounded-surface`.
- Theme: `@stash/web-platform/theme` keeps `system` | `light` | `dark` (default `system`) in the
  platform `KeyValueStore` and toggles the `dark` class on `<html>`, following
  `prefers-color-scheme` while `system`.

### Components

| Spec | `@stash/web-ui` export |
|---|---|
| Button (`raised`, `primary`, `ghost`) | `button`, `button-variants` |
| SegmentedControl | `segmented-control` (radio group; arrows, Home, End) |
| ToggleChip | `toggle-chip` (`v-model:pressed`, `aria-pressed`, `size`) |
| FilterMenu | `filter-menu` (`label`, `options`, `v-model`, `""` for Any, `size`) |
| Input / SearchField | `input`, `search-field` (`size`; `shortcut` adds a trailing `Kbd`) |
| Kbd | `kbd` |
| SectionNav | `section-nav` (`label`), `section-nav-item` (`href`, `active`, `placeholder`): quiet column from `sm` up (36px items), 44px chevron rows on phones |
| ListRow | `list-row` (slots `leading`, `title`, `meta`, `trailing`, extra lines, `#actions` while `selected`), `list-row-title` |
| CompactRow | `compact-row` (48px; slots `leading`, `title`, `meta`, `trailing`, `actions`: shown under the pointer, with keyboard focus, `selected` or `revealed`; emits `update:revealed` on swipe, `hold` on a held finger), `compact-row-title`, `compact-row-thumb`, `compact-row-skeleton`, `site-icon`, `check-toggle` (16px checkbox in a 32px target, `v-model:checked`, `label`) |
| MediaRow | `media-row` (fixed height; slots `thumb`, `title`, `meta`, `summary`, `tags`, `#actions` while `selected`; `unread`), `media-row-title` (15/600; whole row is the target unless `:stretch="false"`), `site-title`, `tag-line`, `media-thumb` (16:9; generated cover from `url`; `video`), `site-cover`, `tag-chip` (24px); text role `text-row-title` |
| MediaHero | `media-hero` (`src`, `url`, `embed`, `title`, `aspect`): at most `min(70vh, 640px)` tall, play button loads the player on demand |
| MediaFit | `media-fit` (`src`, `aspect`, `box`, `fit`; the default slot is drawn in the picture's frame), `media-shape` (ratios, the 1.3–2.1 limits, height cap); used by `media-thumb`, `media-hero`, `post-media`; never an `<img>` with its own `object-fit` |
| Post | `post-card` (`nested` for a quote), `post-byline` (`row` / `card` / `quote`; `meta` slot; `href`), `post-text` (`prose` / `body`; `post-text-parts`), `post-media` (`compact`; `post-media-items` has types and the player document), `avatar` (16 / 24 / 40 / 48); `media-row` `meta-first`, `media-row-title` `:lines="2"`, `media-thumb` `avatar` for a post's row |
| MetaLine | `meta-line`: dot-separated meta line outside a row |
| Notice | `notice` (slots `icon`, default, `action`): quiet banner, `card` with a hairline, one `ghost` `sm` action |
| ActionBar | `action-bar` (`label`): an item's actions; a bottom bar on phones |
| ScrollRow | `scroll-row`: wraps from `sm` up, one sideways-scrolling line on phones, running off both screen edges |
| GroupHeader | `group-header` (`title`, `count`, `meta`, `#actions`; `collapsible` with `v-model:open`; `sticky`) |
| MatchMark | `match-mark` (`tone`: `surface` on muted text, `signal` on full-contrast text) |
| Card | `card`, `card-header`, `card-title`, … |
| Avatar | `avatar-button` |
| App shell | `app-frame`, `app-bar`, `app-bar-search`, `app-main`, `nav-bar`, `nav-tab`, `wordmark` (`size` `md`, `xl`), `logo-mark` (`size` `sm` 28, `md` 44, `lg` 96), `centered-screen` |
| PageHeader | `page-header` (`title`, `subtitle`, `#actions`) |
| SectionHeader | `section-header` (`title`, `count`, `#actions`) |
| Link | `text-link` |
| Menu | `dropdown-menu*`, with `dropdown-menu-radio-group` / `-radio-item` for a choice |
