# @seelater/web-ui

"SeeLater tactile" design system ([docs/design.md](../../../docs/design.md)): presentational components
on [reka-ui](https://reka-ui.com) and Tailwind CSS v4. No feature logic or app state.

## Preset

`apps/web` imports it once: `@import "@seelater/web-ui/styles.css";` (Tailwind, `tw-animate-css`,
Geist, tokens, `@source` for this package).

- Colors: `background`, `surface`, `foreground`, `muted-foreground`, `hairline`, `hairline-row`,
  `signal` (stale / unread / match marks only); shadcn names are aliases. Keep them `#rrggbb`:
  `test/contrast.test.ts` reads them from `styles.css`.
- Tactile utilities: `tactile-raised|primary|sunken|pressed|key|row-selected`, `link-underline`.
- Never remove the `:focus-visible` ring. Dark mode follows the `dark` class on `<html>`
  (`@seelater/web-platform/theme`). Mobile-first: unprefixed is phone, `sm:` / `md:` / `lg:` widen.
- Control tokens: `h-control-sm|md|lg` (32 / 36 / 44), `rounded-control` (8), `rounded-surface`
  (12), `text-title|label|body|prose|meta|key`, `chart-text`, `hit-area` (44px on phones).
  `control/control-variants.ts` holds the shared base, surfaces and sizes.

## Components

One export per `.vue` file, no barrel: `import Button from "@seelater/web-ui/button"`. `cn` merges
class lists (caller's `class` wins).

| Component | Exports |
|---|---|
| button | `button`, `button-variants` (`raised`, `primary`, `ghost`, `secondary`, `destructive`; `sm` / `md` / `lg`, `icon-sm` / `icon` / `icon-lg`) |
| control | `control-variants` |
| input, search-field | `input` (`v-model`, `size`, `mono`), `search-field` (`shortcut`) |
| segmented-control | `segmented-control`, `segmented-control-option` (type) |
| toggle-chip, filter-menu | `toggle-chip` (`v-model:pressed`), `filter-menu` (`plain`) |
| field-popup | `field-popup` (`open`, `label`, `id`, `#panel`, `#alert`), `field-popup-item` |
| tabs | `tabs`, `tabs-list`, `tabs-trigger`, `tabs-content` |
| avatar, kbd, badge | `avatar-button`, `kbd`, `badge`, `badge-variants` |
| list-row | `list-row` (slots `leading`, `title`, `meta`, `trailing`, `actions`), `list-row-title` |
| media-hero, media-fit | `media-hero` (`embed`), `media-fit`, `media-shape` |
| meta-line, action-bar | `meta-line` (`data-shrink`), `action-bar` (`label`) |
| headers | `section-header`, `section-nav`, `section-nav-item`, `page-header` |
| card, dialog, dropdown-menu | `card-*`, `dialog-*`, `dropdown-menu-*` |
| toast | `toaster`, `toast-message` (type); the app owns the list: `<Toaster :toasts @dismiss />` |
| skeleton | `skeleton` (`shape`, `lane`, `index`), `media-row-skeleton`, `compact-row-skeleton`, `list-row-skeleton`, `use-delayed-loading` (150 ms in, 300 ms minimum; `useRevealed` for the fade-in) |
| empty-state, error-state | `empty-state`, `error-state` |
| app shell | `app-frame`, `app-bar`, `app-bar-search`, `app-main`, `nav-bar`, `nav-tab`, `wordmark`, `logo-mark`, `centered-screen` |
| logo | `seelater-mark.svg`, `seelater-mark-sm.svg` ([docs/design.md](../../../docs/design.md#logo)) |
| other | `device-code`, `status-dot`, `match-mark`, `text-link`, `color-swatch` |

`tsconfig.json` sets `vueCompilerOptions.dataAttributes: ["data-*"]` for `data-slot`. Tests cover
behaviour, the preset and WCAG contrast of every token pair. `/_ui` (dev) shows every component.
