// The App Store set: its order, the displays it is made for and the look it is composed in.
import type { Direction } from "../src/screen-page.ts";

// The order a visitor scrolls: the pitch first, then each feature as a user meets it.
export const ORDER = ["inbox", "today", "link", "search", "open-now", "add", "claude"] as const;
export type Key = (typeof ORDER)[number];

export type Display = {
  readonly name: string;
  // CSS pixels at 3x; the layout is drawn for 440 wide and zoomed to the others.
  readonly width: number;
  readonly height: number;
};

// App Store Connect requires the Dynamic Island medium size (6.3") and takes the large one (6.9").
export const DISPLAYS: ReadonlyArray<Display> = [
  { name: "6.9", width: 440, height: 956 },
  { name: "6.3", width: 402, height: 874 },
];
export const SCALE = 3;

// The look of the set; the three were compared side by side before one was chosen.
export const DIRECTION: Direction = "paper";
