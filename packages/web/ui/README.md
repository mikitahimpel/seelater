# @stash/web-ui

"Stash tactile" design system ([docs/design.md](../../../docs/design.md)): presentational
components on [reka-ui](https://reka-ui.com) and Tailwind CSS v4. No feature logic, no app state.

## Preset

`apps/web` imports it once: `@import "@stash/web-ui/styles.css";` (Tailwind, `tw-animate-css`,
Geist and Geist Mono, tokens, `@source` for this package).

- Color tokens: `background`, `surface`, `foreground`, `muted-foreground`, `hairline`,
  `hairline-row`, `signal` (stale / unread / match marks only). shadcn names stay as aliases.
- Tactile utilities: `tactile-raised|primary|sunken|pressed|key|row-selected`, `link-underline`.
- Focus ring (`:focus-visible`) on every focusable element: don't remove it.
- Dark mode follows the `dark` class on `<html>` (set by `@stash/web-platform/theme`).
- Control tokens: heights `h-control-sm|md|lg` (32 / 36 / 44), radii `rounded-control` (8) and
  `rounded-surface` (12), text roles `text-title|label|body|prose|meta|key`, `chart-text`,
  `hit-area` (44px hit area on phones). `control/control-variants.ts` holds the shared base,
  surfaces and sizes.
- Mobile-first: unprefixed utilities are phones; `sm:` / `md:` / `lg:` widen.
- Color tokens stay `#rrggbb`: `test/contrast.test.ts` reads them from `styles.css`.

## Components

One export per `.vue` file, no barrel: `import Button from "@stash/web-ui/button"`.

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
| meta-line | `meta-line` (`data-shrink`) |
| action-bar | `action-bar` (`label`) |
| section-header, section-nav, page-header | `section-header`, `section-nav`, `section-nav-item`, `page-header` |
| card, dialog, dropdown-menu | `card-*`, `dialog-*`, `dropdown-menu-*` |
| toast | `toaster`, `toast-message` (type) |
| skeleton | `skeleton` (`shape`), `media-row-skeleton`, `compact-row-skeleton`, `list-row-skeleton`, `use-delayed-loading` (150 ms in, 300 ms minimum) |
| empty-state, error-state | `empty-state`, `error-state` |
| app shell | `app-frame`, `app-bar`, `app-bar-search`, `app-main`, `nav-bar`, `nav-tab`, `wordmark`, `logo-mark`, `centered-screen` |
| logo | `stash-mark.svg`, `stash-mark-sm.svg` ([docs/design.md](../../../docs/design.md#logo)) |
| other | `device-code`, `status-dot`, `match-mark`, `text-link`, `color-swatch` |

`cn` merges class lists; the caller's `class` wins.

## Notes

- The kit keeps no toast state: the app owns the list and renders `<Toaster :toasts @dismiss />`.
- `tsconfig.json` sets `vueCompilerOptions.dataAttributes: ["data-*"]` for `data-slot`.
- Tests cover behaviour, the Tailwind preset and WCAG contrast of every token pair.
- `/_ui` in dev shows every component in every state.
