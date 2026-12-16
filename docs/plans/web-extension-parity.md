# Web and extension parity with the iPhone app

Plan only. Paths are as of `main` before the SeeLater rename (`@stash/*` becomes the new scope;
folders stay). Web = `apps/web` + `packages/web/*`. Extension = `apps/extension` +
`packages/extension/*` (Zen/Firefox, WXT, popup). iPhone = `apps/ios` + `packages/ios/*`.

## 1. Feature matrix

Files are where the work lands.

| Feature | iPhone | Web | Extension | Files |
|---|---|---|---|---|
| Today (digest picks, greeting, progress) | has | missing | missing | `ios/digest`; `GET /digest/latest` exists, no web or popup caller |
| Evening reminder | has (local notification) | missing | missing | `ios/digest` |
| Inbox, Photos-style header | has | partial: feeds Inbox/New/Seen/Done, filters, day groups | partial: last 5 | `web/links/src/list/*`, `ext/popup` |
| Search in Inbox, plain-words chips | has (on-device model) | partial: keyword/hybrid box, recents | partial: popup filter | `web/search`, `ios/links` |
| Search home (recents, topics, recently saved, rediscover) | has | partial: recents only | missing | `web/search/src/search-box.vue` |
| Link page: cover card, summary, tags | has | has | missing | `web/links/src/details/link-details-page.vue` |
| More like this | has | missing | missing | `web/links/src/details` |
| Open / Done / Share | has | partial: Open, Done, Copy, Delete; no Share | partial: Open, Remove | `web/links/src/link-actions.vue`, `web/platform/src/share.ts` |
| Edit title and tags | has (`PATCH /links/:id`) | missing | partial: tag field after save | `web/links/src/details`, `ext/popup` |
| Open on another device | has (`POST /devices/:id/commands`) | missing | executes commands only | `ext/device-commands`, `web/links` |
| Cover framework (photo/card/logo/well, avatars, letterbox) | has | partial: letter and hue fallback | partial: favicon and letter | `ios/ui/Well/CoverLayout.swift`, `web/ui/src/media-row/media-thumb.vue`, `media-fit` |
| Open now grouped by device or topic | has | partial: by device, space, window | missing | `web/open-tabs`, `web/ui` |
| Close all / Save all, with undo | has | partial: Done all dialog, per-row keys | partial: Save all and close, no undo | `web/open-tabs/src/done-all-dialog.vue`, `ext/capture` |
| Add a link (paste, copied-link banner) | has | partial: typed in header box, `/save` | has: save tab | `web/search/src/search-box.vue`, `ext/capture` |
| Use with Claude (connector card, onboarding) | has | partial: Claude guide in Devices | missing | `web/connect/src/guides/claude-guide.vue` |
| Account (devices, reminder, open links in) | has | has: Settings | partial: options page | `web/settings`, `ext/options` |
| Well motion language | has | missing | missing | `ios/ui`, `docs/design.md` |
| New logo and sign-in | has | partial: mark in place, plain sign-in | has: mark and icons | `web/auth/src/login-page.vue`, `docs/design.md#logo` |
| Pairing, device mode | has | has | has | none |

## 2. Gaps

### Web

| Gap | Build on the web | Keys | Native only |
|---|---|---|---|
| Today | Route `/today` before Inbox: greeting, up to 3 picks from `GET /digest/latest`, "n of 3 read", Done on a pick; empty state says what fills it | `g t` opens Today, `e` marks done | Evening reminder: the web asks for no notifications |
| Command bar | `Cmd/Ctrl+K` opens a bar over the header search: saved links and actions (Save this URL, go to Inbox / Open now / Settings, Copy connector address), recent searches | `Cmd+K`, arrows, Enter; `/` still focuses search | none |
| Search home and chips | Focused empty box shows recents, topics (top tags), recently saved, rediscover (old Seen links). A typed phrase shows removable chips (status, space, device, period) from a small client parser: "last week", "on the Mac", a known device, space or tag | Backspace removes the last chip | Understanding by an on-device model |
| More like this | Section on the link page: `GET /search?q=<title>&mode=semantic`, without the link itself, top 4 | none | none |
| Edit, Share, Open on device | Link page menu: Edit title and tags (dialog, `PATCH`), Share (`navigator.share`, else copy), Open on a device (`open-url` command, only devices in control mode) | `e` edit, `o` open, `d` done, `s` share | none |
| Covers | Port the cover table (section 3) into `web-ui` | none | Vision saliency crop: web uses a centred `object-position` unless the server gives a focal point |
| Open now groups | Group by topic, fall back to registrable domain, single-tab sites into "Other"; card with stacked icons, count, Close all, Save all, 5 s Undo toast; filter "Older than 2 weeks" | `w` close, `s` save, `x` pick, `Shift+W` close group | Topic naming by on-device model: use server enrichment, else domain |
| Add a link | Header box saves a pasted URL on Enter; dropping a link on the page saves it | `Cmd+Shift+V` saves the clipboard URL | Copied-link banner, Siri, Action button, share sheet |
| Use with Claude | Card on Today (once, dismissable) and in Settings > Devices: connector address with Copy, three steps, example questions | none | none |
| Account | Nothing: reminder and "open links in" are iPhone settings | none | Reminder, open-in browser |
| Motion, logo, sign-in | Section 3 | none | none |

### Extension popup

| Gap | Popup |
|---|---|
| Quick save of the current tab | has (`Alt+Shift+S`); add the sink-into-the-well tick on success |
| Save all tabs | "Save all tabs (n)" beside "Save all and close", Undo for 8 s that deletes only links this save created |
| Add to a space | Space picker beside Save (Zen workspace from `SpaceOf`, plus `GET /spaces`); changes the saved link's space with `PATCH` |
| This page's saved state | Top row: not saved / Saved (when, tags) / Done; Done and Reopen in place; follows tab changes |
| Open now for this browser | This device's tabs only (`GET /tabs`), same grouping as web; Close group, Save group. The cross-device list stays on the web |
| Use with Claude | Footer row: connector address, Copy, link to the guide; gone once copied |
| Today | One line "2 picks today" opening `/today` |
| Search | Popup field searches the store (`GET /search`), 5 hits with covers |
| On-device model, share sheet, Siri, widget, haptics | native only |

## 3. Shared needs

Contracts first, in one PR before any UI.

| Need | Change | Why |
|---|---|---|
| Tab topics | `Tab` gets an optional `topic`; `POST /tabs/topics` names a batch of titles through enrichment, cached per url | Web and popup group without an on-device model |
| Search intent | none: `/search` filters by device, `since`, space, tag, status | Chips run on the client |
| Similar links | none at first: `/search?mode=semantic` with the title; add `GET /links/:id/similar` only if results are poor | |
| Link cover | `Link` gets optional `cover { url, width, height, kind, edgeColor }`, set by enrichment | Web draws without downloading to classify; iPhone keeps its classifier as fallback |
| Today picks | `GET /digest/latest` highlights carry `cover` | Today matches |
| Open on device, Undo | none: `OpenUrlPayload` and `DELETE /links/:id` exist | |

Every new endpoint gets a case in `packages/backend/server/test/user-isolation.test.ts` and
`conformance-fixtures.ts`; `pnpm codegen` keeps the Swift client in step.

- **Cover rules, web port** (`web-ui`, new `cover-layout.ts`, tested cell by cell like
  `CoverLayout`): accept a picture only if at least 200 px wide and at most 3:1 after trimming flat
  black bars; kind `photo`, `card` or `logo` is decided on the server; frames `thumbnail` (square,
  radius 22%), `card` (4:3, radius 18), `hero` (radius 28); photo fills; card shows whole at 6%
  inset on its edge colour; logo at 60, 40 and 30%; GitHub rows use the owner's avatar; a missing
  picture is the well (SVG seeded by host), never a letter. 0.5 px rim at foreground 10%, never
  stretched. The extension copies the pure table (no `web-*` imports).
- **Tokens**: `--signal` stays the one accent. Add well tokens (slate `#141518` to `#202126`,
  copper hairline) to `web-ui/src/styles.css`, copied by hand into `ext-popup/src/tokens.css`.
  Flat surfaces, no purple or amber gradients.
- **Logo**: `docs/design.md#logo` already has the turned-steps mark. Web sign-in takes the iPhone's
  dark screen (mark over faint rings, dark in both themes). Regenerate with
  `pnpm --filter @stash/web icons` and the extension's `icons`.
- **Motion** (CSS and View Transitions, all behind `prefers-reduced-motion`): sink into the well on
  Done (steps scale down with a core flash, 350 ms, `cubic-bezier(0.32, 0.72, 0, 1)`); ripple on
  the sign-in mark (rings brighten in sequence, 800 ms); card to page with
  `document.startViewTransition` and a `view-transition-name` on the cover; list drop (8 px and
  fade, 200 ms); count roll on "1 of 3 read". Reduced motion: fades only. "Nothing moves when data
  arrives" still holds.

## 4. PRs

Every PR: `pnpm turbo run lint format:check typecheck test --filter=...[origin/main]`, light and
dark screenshots in `docs/screenshots/`; web PRs also `audit:layout` and `check:loading` green.

### Shared

| # | PR | Acceptance |
|---|---|---|
| S1 | contracts: tab topics, link cover, digest picks with covers; backend enrichment and isolation cases | contract and backend tests, `pnpm codegen` clean, iPhone still builds |

### Web

| # | PR | Acceptance |
|---|---|---|
| W1 | Covers and tokens: `cover-layout.ts`, well cover, used in rows, link page, Open now | a test per table cell; every kind in the `/_ui` gallery; no layout shift |
| W2 | Link page: edit, share, open on device, More like this, keys | component tests for edit and open-on; user-isolation case; screenshots |
| W3 | Command bar and search home with chips | tests for chip parsing and keys; keyboard walk; screenshots focused, typing, chips |
| W4 | Today, Use with Claude card, new sign-in | Today at 1440 and 390, empty and full; `walk:sign-in` green; card shown once |
| W5 | Open now groups with Close all, Save all, Undo, age filter; motion pass | `check:live-updates` and `check:tab-switch` green; reduced-motion screenshot; short video |

### Extension

| # | PR | Acceptance |
|---|---|---|
| E1 | Popup: this page's state, Done and Reopen, add to a space, well covers, tokens | `popup-page.test.ts` cases; screenshots for not saved, saved, done |
| E2 | Save all tabs with Undo, Today line, search field | capture tests: undo deletes only created links; screenshots |
| E3 | Open now for this browser: groups, Close group, Save group | tests over fake tabs; topic then domain; screenshots |
| E4 | Use with Claude row; sink-into-the-well on save | page test; reduced-motion path; options page unchanged |

Order: S1, then W1 and E1 in parallel, W2, W3, E2, W4, E3, W5, E4.

## Decisions

- Topics come from server enrichment, not a browser model; without them, domain grouping.
- Search chips use a small client parser, not an LLM call per query.
- No web notifications; the evening reminder stays on the iPhone.
- The popup shows only this browser's tabs; the cross-device list stays on the web.
