// The App Store set: its frames in order, the captures they are made of and the displays.

// The order a visitor scrolls: the pitch first, then each feature as a user meets it.
// Each frame has a headline in messages/ and a layout in src/strip-layout.ts.
export const FRAMES = [
  "pitch",
  "share",
  "today",
  "search",
  "summary",
  "open-now",
  "claude",
  "widget",
] as const;
export type Frame = (typeof FRAMES)[number];

// The Simulator captures the frames use, each one flow in capture.ts. The widget comes last:
// the Home Screen's widget gallery lists the app only once it has been launched.
export const CAPTURES = [
  "today",
  "inbox",
  "link",
  "search",
  "open-now",
  "share",
  "claude",
  "widget",
] as const;
export type Capture = (typeof CAPTURES)[number];

// The set is dark, like the app icon: captures are taken in dark mode.
export const THEME = "dark";

// One frame is drawn on 440 x 956 points: the 6.9" display, rendered at 3x.
export const FRAME_WIDTH = 440;
export const FRAME_HEIGHT = 956;
export const SCALE = 3;

export type Display = {
  readonly name: string;
  // CSS pixels at 3x; the strip is drawn for 440 wide and zoomed to the others.
  readonly width: number;
  readonly height: number;
};

// App Store Connect requires the Dynamic Island medium size (6.3") and takes the large one (6.9").
export const DISPLAYS: ReadonlyArray<Display> = [
  { name: "6.9", width: 440, height: 956 },
  { name: "6.3", width: 402, height: 874 },
];
