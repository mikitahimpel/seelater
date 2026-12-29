# @seelater/config-design-tokens

The one set of design tokens for the web app and the landing, taken from the iPhone app so both
read as its relatives. Values live in `src/design-tokens.ts`; `pnpm --filter
@seelater/config-design-tokens write` turns them into `tokens.css` (CSS custom properties,
`--sl-*`). The test fails when `tokens.css` is stale or a text colour falls under 4.5:1.

```css
@import "@seelater/config-design-tokens/tokens.css";
```

- Light on `:root`; dark on `:root[data-theme="dark"]`, and on a `:root` without `data-theme`
  when the system is dark (no script). Each page sets `data-theme` in `<head>` before the first
  paint from the stored choice (System / Light / Dark).
- Text roles (`row-title`, `row-body`, `body`, `meta`) are a step smaller on desktop and the iOS
  sizes under 640px.
- A config package: the landing (which may only take `config-*`) and every `web-*` package can
  depend on it. Contexts still share no code; this is values only.

## iOS mapping

| Token | Light | Dark | iOS source |
|---|---|---|---|
| `color-background` | `#ffffff` | `#000000` | `systemBackground` |
| `color-background-grouped` | `#f2f2f7` | `#000000` | `systemGroupedBackground` |
| `color-surface` | `#ffffff` | `#1c1c1e` | `secondarySystemGroupedBackground` (cells, menus) |
| `color-surface-raised` | `#ffffff` | `#2c2c2e` | `tertiarySystemBackground` |
| `color-chrome` | `#f2f2f7` | `#2c2c2e` | `tertiarySystemGroupedBackground` (title bars) |
| `color-label` | `#000000` | `#ffffff` | `label` |
| `color-label-secondary` | `#6c6c70` | `#98989f` | `secondaryLabel`, made solid for 4.5:1 |
| `color-label-tertiary` | `#aeaeb2` | `#636366` | `systemGray2` / `systemGray` dark (placeholders) |
| `color-separator` | `#d1d1d6` | `#38383a` | `opaqueSeparator` |
| `color-separator-row` | `#e5e5ea` | `#2c2c2e` | `systemGray5` (between list rows) |
| `color-fill` … `-quaternary` | grey 20 / 16 / 12 / 8% | 36 / 32 / 24 / 18% | `systemFill` … `quaternarySystemFill` (chips, fields, cards) |
| `color-copper` | `#cc5f26` | `#ff9a55` | `Color.copper`, `BrandPalette.copper` (dots and marks only) |
| `color-destructive` | `#d70015` | `#ff453a` | `systemRed` (accessible light variant) |
| `color-overlay` | black 30% | black 60% | sheet dimming |
| `radius-control` | capsule | | `Capsule()`, `.buttonBorderShape(.capsule)` |
| `radius-card` | 18px | | `CoverLayout.cardCornerRadius` |
| `radius-feature` | 28px | | `CoverLayout.heroCornerRadius`, `UseWithClaudeCard` |
| `radius-thumb` | 22% | | `CoverLayout.thumbnailCornerShare` |
| `radius-small` | 10px | | inner elements (keycaps, small tiles) |
| `font-sans`, `font-display`, `font-mono` | system stack | | SF Pro Text / Display, SF Mono |
| `text-large-title` … `text-caption` | 34/41 bold … 12/16 | | Dynamic Type, Large (`SeeLaterTextStyle`) |
| `space-1` … `space-12` | 4, 8, 12, 16, 20, 24, 32, 48 | | paddings in `packages/ios` (20 is the card padding) |
| `duration`, `ease-out`, `press-scale` | 200ms, ease-out, 0.97 | | `.spring(duration: 0.25, bounce: 0)`, `ActionBarMetrics.pressedScale` |
| `duration-theme` | 180ms | | theme crossfade on the web |
