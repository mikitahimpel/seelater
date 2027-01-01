// Where each frame's objects sit. x is measured from the frame's left edge and may run past it:
// an object that crosses a seam continues in the next frame, which is what ties the set together.
import type { Crop, Kit } from "./strip-page.ts";

// Regions of real UI in the captures, in their points (440 x 956).
const CROPS = {
  searchChips: [0, 56, 440, 108],
  searchResults: [0, 176, 440, 240],
  claudeAsk: [22, 580, 396, 120],
  widget: [42, 463, 362, 172],
} as const satisfies Record<string, Crop>;
// The web app's Open now in docs/screenshots (1440 wide): the column with the devices.
const WEB_OPEN_NOW_FILE = "open-now-two-devices-dark-desktop.png";
const WEB_OPEN_NOW: Crop = [240, 0, 960, 960];

type FrameLayout = (kit: Kit, at: (dx: number) => number) => ReadonlyArray<string>;

export const LAYOUTS = {
  // The real icon, large and cut by the left edge; the article runs on into frame 2.
  pitch: (kit, at) => [
    kit.phone({ x: at(200), y: 300, w: 310, capture: "link" }),
    kit.icon({ x: at(-80), y: 470, w: 360, rot: -8, z: 4 }),
  ],
  // The share extension's confirmation over the Inbox the link lands in.
  share: (kit, at) => [
    kit.phone({ x: at(90), y: 410, w: 340, capture: "inbox" }),
    kit.saved({ x: at(14), y: 300, w: 412, rot: -2, z: 6 }),
  ],
  // Today at 1.3x: only its top fits, and it runs on into frame 4.
  today: (kit, at) => [kit.phone({ x: at(24), y: 290, w: 580, capture: "today" })],
  // The words understood and the results, lifted over Today's edge; the phone below, blurred.
  search: (kit, at) => [
    kit.lift({
      x: at(24),
      y: 290,
      capture: "search",
      crop: CROPS.searchChips,
      s: 0.9,
      radius: 26,
      z: 6,
    }),
    kit.lift({
      x: at(24),
      y: 410,
      capture: "search",
      crop: CROPS.searchResults,
      s: 0.9,
      radius: 26,
      z: 6,
    }),
    kit.phone({ x: at(90), y: 660, w: 300, capture: "search", z: 1, blur: 3, dim: 0.5 }),
  ],
  // The summary and tags of one link; the icon comes back across the seam into frame 6.
  summary: (kit, at) => [
    kit.phone({ x: at(20), y: 300, w: 380, capture: "link", z: 3 }),
    kit.icon({ x: at(330), y: 690, w: 220, rot: 10, z: 4 }),
  ],
  // The web app large, running into frame 7, the iPhone in front.
  "open-now": (kit, at) => [
    kit.browser({ x: at(40), y: 300, w: 540, file: WEB_OPEN_NOW_FILE, crop: WEB_OPEN_NOW, z: 1 }),
    kit.phone({ x: at(196), y: 560, w: 230, capture: "open-now", z: 4 }),
  ],
  // The connector screen, what to ask lifted over it.
  claude: (kit, at) => [
    kit.phone({ x: at(140), y: 300, w: 370, capture: "claude" }),
    kit.lift({
      x: at(14),
      y: 640,
      capture: "claude",
      crop: CROPS.claudeAsk,
      s: 1.02,
      radius: 28,
      z: 6,
    }),
  ],
  // The widget, large, and the icon once more, cut by the last edges.
  widget: (kit, at) => [
    kit.lift({
      x: at(20),
      y: 320,
      capture: "widget",
      crop: CROPS.widget,
      s: 1.1,
      radius: 34,
      z: 6,
    }),
    kit.icon({ x: at(200), y: 600, w: 300, rot: 12, z: 3 }),
  ],
} as const satisfies Record<string, FrameLayout>;
