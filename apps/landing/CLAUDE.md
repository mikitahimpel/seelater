# CLAUDE.md — apps/landing

Read the root [CLAUDE.md](../../CLAUDE.md) first.

## Purpose

The public landing page of SeeLater at the apex `seelater.link`: one `index.html`, its stylesheet
`src/landing.css`, a few TypeScript modules in `src/`, the favicon and the product screenshots in
`public/`. The build (`vite build`) ships about 12 KB of JavaScript and 20 KB of CSS, no cookies, no
analytics and no third-party origin: the scripts are bundled from this app, the type is the
system's (SF on Apple devices), and one small inline script in `<head>` sets the theme. It is
deployed as an assets-only Worker (`Landing` in the root
`alchemy.run.ts`, see [docs/deploy.md](../../docs/deploy.md#the-landing-page)). The web app it links
to is `https://app.seelater.link`.

## May depend on

- `@seelater/config-*` (dev tooling and `@seelater/config-design-tokens`, the shared colours,
  radii, type and motion) and third-party packages from the catalog.

It shares no code with any context: copy (a colour token, an icon) instead of importing.
oxlint enforces this.

## Design: a page that moves

The page takes its colours, fonts and motion from `@seelater/config-design-tokens` (the iPhone
app's values; `--sl-*`, mapped to the page's own names at the top of `src/landing.css`), light and
dark both designed. The bar is craft (the product itself moving on screen, scroll-driven reveals,
springs), not a look to copy. The rules:

- **Theme.** System / Light / Dark (`.theme-switch` in the header, `src/theme.ts`), stored in
  `localStorage` (`seelater:theme`, this origin only, no cookie). The inline script in `<head>`
  sets `data-theme` and `data-theme-choice` on `<html>` before the first paint; the control's
  thumb follows `data-theme-choice` in CSS. Switching is one view-transition crossfade
  (`--sl-duration-theme`), none under reduced motion. Never add a second inline script.

- **Languages.** Every word a reader meets comes from `messages/<language>.json` (English is the
  source; a new language is one new file). The page marks it: `data-i18n` (an element's one run of
  text), `data-i18n-attr` (attributes), `data-i18n-values`, `data-i18n-count` (a plural, whose
  forms land in `data-forms` for the scenes). The build (`scripts/landing-languages.ts`) writes the
  page once per catalog, English at `/` and the others at `/<language>/`, each with its
  `<html lang>`, canonical address, `hreflang` links and the language links in the footer, so every
  page is complete without a script. The inline script in `<head>` also picks the page: the stored
  choice (`seelater:language`, set by the footer links), else on `/` the browser's first language
  with a page. The scenes' invented links, tab groups and typed phrase stay English, marked
  `lang="en"`; OG images stay English. `smoke/landing-languages.test.ts` builds the pages and fails
  on unmarked words or a catalog out of step.
- **Light comes from the well's core only.** The well is the mark: steps of rounded squares, each
  turned 7°, falling to a warm lit core, drawn live on a canvas (`src/well.ts`). No purple or blue
  gradient meshes, no glowing borders, no gradient text, no orange-to-amber wallpaper, no glow
  behind a mockup. A gradient is allowed only inside the well, its core and its covers
  (`smoke/landing-page.test.ts` checks the page and section backgrounds).
- **Every section is complete at rest.** The markup of a scene is its finished frame: with no
  script, or with `prefers-reduced-motion`, the page shows still frames and nothing is hidden until
  it is scrolled to. A scene only replays its frame while it is on screen, and puts the frame back
  when it leaves.
- **The hero paints before any script.** `.well-static` draws the same well in CSS at a reserved
  aspect ratio, so there is no layout shift; the canvas fades in over it.
- **Motion.** Scroll-driven reveals are CSS `animation-timeline: view()` (`.rise`, the phones, the
  devices row) with an `IntersectionObserver` fallback in `src/main.ts` that only lifts (a
  transform, never opacity). Interactions are springs (`src/well.ts`) and the
  `--ease-out` / `--settle` curves; things that fall (a link into the well) ease in. Only
  `transform`, `opacity` and `filter` animate. Nothing blocks reading.
- **Scenes** (`src/scenes.ts`, `data-scene`): `inbox` (links from every device drop into one list),
  `done` (a link sinks into the well and comes out), `tabs` (80 tabs settle into groups), `search`
  (a phrase is typed and understood), `claude` (a question, a tool call, an answer). They use
  rebuilt UI fragments with invented data (`example.com` and friends), next to the real screenshots.
- **Scene frames.** Every scene sits in an app window (`.window`: title bar, optional sidebar,
  `--window` a step lighter than the page); Claude is a window on a flat desk with a menu bar, no
  Dock. A selected state is a fill and weight, never an orange outline; copper stays a small dot.
  Scattered tabs stay inside `.groups` and the group titles fade while they do.
- **Well motion language** follows the iPhone app (`packages/ios/CLAUDE.md`): things sink into the
  well when done, come out when opened, the rings ripple and turn like a dial.
- The logo is the small mark of the web kit (`packages/web/ui/src/logo/stash-mark-sm.svg`), copied
  as `public/favicon.svg` and inline in the header with its ids prefixed `landing-mark-`.

- **Screenshots.** `public/screens/*.webp` are the iPhone app's Inbox, Today, Add (the sheet with
  the live preview of a pasted `https://example.com`), Open now and Search, light and dark, taken
  in the simulator (iPhone 17 Pro) with `-demo -still` (Search with the plain-words phrase "tools
  I saved last week"), the status bar set to 9:41 (`xcrun simctl status_bar`), scaled to 640 px
  wide with ffmpeg. The hero trio is Inbox, Today, Add; Open now and Search sit beside their
  scenes. Each `<picture>`'s dark `<source data-scheme="dark">` follows the system, and
  `src/theme.ts` points its `media` at the chosen theme. Refresh them
  when those screens change, and wait until the covers have loaded: never shoot a placeholder.
- **Rebuilt fragments** copy the app's rows: a 22% radius square cover, a copper dot before an
  unread title, title, two-line summary, `site · age`, a chevron; a large title with its count;
  pill search field; chips with a ×. Change them together with the screenshots.
- **Covers.** `public/covers/*.webp` are 120 px squares of the demo photos the iPhone app's `-demo`
  links carry (`apps/ios/DemoPictures`, all CC0, credits in
  its `CREDITS.md`), so the rebuilt rows match the screenshots. A cover is decoration: empty `alt`
  and `aria-hidden`. A row with no picture keeps the well cover, as in the app.
- **Share image.** `public/og.png` (1200 x 630) is drawn by `scripts/og.ts` (`pnpm --filter
  @stash/landing og`) from SVG and Geist, never by hand; the web app's `index.html` points at the
  same `https://seelater.link/og.png`.
- **App Store.** Until the app is in the store, the "Coming to the App Store" control is an inert,
  dashed `<span>`, never a link or a badge (`smoke/landing-page.test.ts` checks it).
- **Keep it light.** JS and CSS together stay under about 400 KB (it is 32 KB); no new dependency
  for motion.

## Tests and checks

- `smoke/landing-page.test.ts` reads the app's own files: the links, the App Store placeholder,
  images and alt text, only bundled module scripts and no cookie, fetch or other origin in them, no
  gradient wallpaper, a reduced-motion answer.
- `pnpm --filter @stash/landing build && pnpm --filter @stash/landing screenshots <dir>` scrolls the
  built page and captures it at 1440 and 402 px wide, light and dark, as
  `landing-<scheme>-<desktop|phone>.png`. The current ones are in `docs/screenshots/`.
  `SEELATER_LANDING_LOCALE=ru` opens it with a browser in that language.
