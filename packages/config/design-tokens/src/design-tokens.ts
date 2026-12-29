// SeeLater's design tokens, taken from the iPhone app (packages/ios/ui) so the web app and the
// landing read as its relatives. README.md maps each token to its iOS source. `tokens.css` is
// written from this file by `pnpm --filter @seelater/config-design-tokens write`.

export type Scheme = "light" | "dark";

export interface SchemeValue {
  readonly light: string;
  readonly dark: string;
}

const both = (light: string, dark: string): SchemeValue => ({ light, dark });

export const colors = {
  background: both("#ffffff", "#000000"),
  "background-grouped": both("#f2f2f7", "#000000"),
  surface: both("#ffffff", "#1c1c1e"),
  "surface-raised": both("#ffffff", "#2c2c2e"),
  chrome: both("#f2f2f7", "#2c2c2e"),
  label: both("#000000", "#ffffff"),
  // iOS draws secondary text at 60% alpha, which is 3.4:1 on white; these solid greys keep
  // the same look at 4.5:1 or more on every background above.
  "label-secondary": both("#66666b", "#98989f"),
  "label-tertiary": both("#aeaeb2", "#636366"),
  separator: both("#d1d1d6", "#38383a"),
  "separator-row": both("#e5e5ea", "#2c2c2e"),
  fill: both("rgba(120, 120, 128, 0.2)", "rgba(120, 120, 128, 0.36)"),
  "fill-secondary": both("rgba(120, 120, 128, 0.16)", "rgba(120, 120, 128, 0.32)"),
  "fill-tertiary": both("rgba(118, 118, 128, 0.12)", "rgba(118, 118, 128, 0.24)"),
  "fill-quaternary": both("rgba(116, 116, 128, 0.08)", "rgba(116, 116, 128, 0.18)"),
  copper: both("#cc5f26", "#ff9a55"),
  destructive: both("#d70015", "#ff453a"),
  "on-destructive": both("#ffffff", "#000000"),
  overlay: both("rgba(0, 0, 0, 0.3)", "rgba(0, 0, 0, 0.6)"),
} as const satisfies Record<string, SchemeValue>;

export type ColorName = keyof typeof colors;

export const radii = {
  control: "9999px",
  small: "10px",
  card: "18px",
  feature: "28px",
  thumb: "22%",
} as const;

export const space = {
  "1": "4px",
  "2": "8px",
  "3": "12px",
  "4": "16px",
  "5": "20px",
  "6": "24px",
  "8": "32px",
  "12": "48px",
} as const;

export const fonts = {
  sans: 'system-ui, -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, "Helvetica Neue", sans-serif',
  display:
    '"SF Pro Display", system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", sans-serif',
  mono: 'ui-monospace, "SF Mono", SFMono-Regular, Menlo, Consolas, monospace',
} as const;

export interface TextStyle {
  readonly size: string;
  readonly line: string;
  readonly weight: string;
}

const text = (size: number, line: number, weight: number): TextStyle => ({
  size: `${size}px`,
  line: `${line}px`,
  weight: String(weight),
});

// iOS Dynamic Type at the default (Large) size.
export const textStyles = {
  "large-title": text(34, 41, 700),
  title: text(28, 34, 700),
  title2: text(22, 28, 700),
  title3: text(20, 25, 600),
  headline: text(17, 22, 600),
  body: text(17, 22, 400),
  callout: text(16, 21, 400),
  subheadline: text(15, 20, 400),
  footnote: text(13, 18, 400),
  caption: text(12, 16, 400),
} as const satisfies Record<string, TextStyle>;

export interface TextRole {
  readonly desktop: TextStyle;
  readonly phone: TextStyle;
}

// Dense desktop lists read better a step smaller than iOS; at phone width the roles are the iOS
// styles themselves.
export const textRoles = {
  // Two title lines must fit the fixed 120px phone row, so 16/20 (callout size) rather than 17/22.
  "row-title": { desktop: text(15, 20, 600), phone: text(16, 20, 600) },
  "row-body": { desktop: text(14, 20, 400), phone: textStyles.subheadline },
  body: { desktop: text(15, 22, 400), phone: textStyles.body },
  meta: { desktop: textStyles.footnote, phone: textStyles.footnote },
} as const satisfies Record<string, TextRole>;

export const phoneMaxWidth = "639px";

export const motion = {
  "duration-quick": "150ms",
  duration: "200ms",
  "duration-theme": "180ms",
  "ease-out": "cubic-bezier(0.23, 1, 0.32, 1)",
  "ease-drawer": "cubic-bezier(0.32, 0.72, 0, 1)",
  "press-scale": "0.97",
} as const;
