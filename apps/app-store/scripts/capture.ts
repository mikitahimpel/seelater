// Captures the iPhone app's screens for the App Store set from the Simulator.
// Usage: node scripts/capture.ts <SeeLater.app> [--only <screen>]
// The account is the app's own `-demo` one (invented links and tabs, CC0 pictures, no server).
// Runs on the Mac, under `maitred acquire ios-sim`; agent-device drives the app.
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import * as Paths from "./paths.ts";
import * as Screens from "./screens.ts";

const BUNDLE_ID = "link.seelater.ios";
const SPRINGBOARD = "com.apple.springboard";
const DEVICE_NAME = "SeeLater App Store";
const DEVICE_TYPE = "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max";
// AGENT_DEVICE_SESSION reuses a session whose runner is already prepared.
const SESSION = process.env["AGENT_DEVICE_SESSION"] ?? "seelater-app-store";
// The runner's xcodebuild may wait in the maitred queue on a busy Mac.
const RUNNER_TIMEOUT_MS = 50 * 60 * 1000;
// How long a screen may take to show what the flow waits for.
const WAIT_MS = 20_000;
// Covers fade in and lists settle after a tap; a shot taken earlier catches the fade.
const SETTLE_MS = 3500;
// The first launch decodes every demo picture before Today is complete.
const LAUNCH_SETTLE_MS = 12_000;

// Coordinates are points on the iPhone 17 Pro Max; only SpringBoard steps need them.
type Point = readonly [x: number, y: number];

type Step =
  | { readonly press: string }
  | { readonly tap: Point }
  | { readonly longpress: Point }
  | { readonly swipe: readonly [from: Point, to: Point] }
  | { readonly fill: readonly [target: string, text: string] }
  | { readonly wait: string }
  | { readonly key: "enter" };

type Flow = {
  // Another app to open instead of SeeLater, such as SpringBoard for the widget gallery.
  readonly bundleId?: string;
  readonly arguments: ReadonlyArray<string>;
  readonly steps: ReadonlyArray<Step>;
};

const FLOWS: Record<Screens.Capture, Flow> = {
  today: { arguments: [], steps: [] },
  inbox: { arguments: [], steps: [{ press: "id=tab-inbox" }] },
  link: {
    arguments: [],
    steps: [{ press: "id=tab-inbox" }, { press: 'role=cell label="In praise of slow software"' }],
  },
  search: {
    arguments: [],
    steps: [
      { press: "id=tab-inbox" },
      { fill: ["role=search", "software I saved this week"] },
      { wait: "id=understood-chips" },
      // Return hides the keyboard so the results fill the screen.
      { key: "enter" },
    ],
  },
  "open-now": { arguments: [], steps: [{ press: "id=tab-open-now" }] },
  // The share sheet as another app shows it, just after the link was saved.
  share: { arguments: ["-share-preview"], steps: [] },
  claude: {
    arguments: ["-claude-onboarding"],
    steps: [{ press: 'role=button label="Show me"' }, { wait: "id=use-with-claude-card" }],
  },
  // The widget gallery's preview: it shows the widget's sample content, while a widget placed
  // on the Home Screen in -demo has no data and shows its placeholder.
  widget: {
    bundleId: SPRINGBOARD,
    arguments: [],
    steps: [
      // A long press on an empty spot of the Home Screen starts editing it.
      { longpress: [220, 600] },
      { press: 'label="Edit"' },
      { press: 'role=cell label="Add Widget"' },
      { fill: ["role=search", "SeeLater"] },
      // The first search result, SeeLater's widgets.
      { tap: [130, 270] },
      // The gallery opens on the small size; one swipe shows the medium one.
      {
        swipe: [
          [380, 560],
          [60, 560],
        ],
      },
    ],
  },
};

function run(command: string, args: ReadonlyArray<string>): string {
  return execFileSync(command, args, { encoding: "utf8", stdio: ["ignore", "pipe", "inherit"] });
}

// Cleanup must not hide the error that stopped the capture.
function closeQuietly(command: string, args: ReadonlyArray<string>): void {
  try {
    run(command, args);
  } catch {
    console.error(`could not run ${command} ${args.join(" ")}`);
  }
}

function agentDevice(args: ReadonlyArray<string>): void {
  run("agent-device", [...args, "--session", SESSION]);
}

// Starting the runner (open, prepare) may wait for an xcodebuild slot; taps do not.
function agentDeviceStarting(args: ReadonlyArray<string>): void {
  agentDevice([...args, "--timeout", String(RUNNER_TIMEOUT_MS)]);
}

function pause(milliseconds: number): void {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, milliseconds);
}

function findOrCreateDevice(): string {
  const listing = JSON.parse(run("xcrun", ["simctl", "list", "devices", "available", "-j"])) as {
    devices: Record<string, ReadonlyArray<{ name: string; udid: string }>>;
  };
  const existing = Object.values(listing.devices)
    .flat()
    .find((device) => device.name === DEVICE_NAME);
  if (existing !== undefined) return existing.udid;
  return run("xcrun", ["simctl", "create", DEVICE_NAME, DEVICE_TYPE]).trim();
}

type Theme = "light" | "dark";

function isBooted(udid: string): boolean {
  return run("xcrun", ["simctl", "list", "devices", "booted"]).includes(udid);
}

// English, a 12-hour clock and the status bar Apple's own pictures show.
function prepareDevice(udid: string, app: string, theme: Theme): void {
  if (!isBooted(udid)) run("xcrun", ["simctl", "boot", udid]);
  run("xcrun", ["simctl", "bootstatus", udid, "-b"]);
  const defaults = ["simctl", "spawn", udid, "defaults", "write", "-g"];
  run("xcrun", [...defaults, "AppleLocale", "en_US"]);
  run("xcrun", [...defaults, "AppleLanguages", "-array", "en-US"]);
  run("xcrun", [...defaults, "AppleICUForce12HourTime", "-bool", "true"]);
  run("xcrun", ["simctl", "install", udid, app]);
  run("xcrun", ["simctl", "ui", udid, "appearance", theme]);
  run("xcrun", [
    "simctl",
    "status_bar",
    udid,
    "override",
    "--time",
    "9:41",
    "--dataNetwork",
    "wifi",
    "--wifiMode",
    "active",
    "--wifiBars",
    "3",
    "--cellularMode",
    "active",
    "--cellularBars",
    "4",
    "--batteryState",
    "discharging",
    "--batteryLevel",
    "100",
    "--operatorName",
    "",
  ]);
}

function runStep(step: Step): void {
  if ("press" in step) {
    agentDevice(["press", step.press]);
    return;
  }
  if ("tap" in step) {
    agentDevice(["press", ...step.tap.map(String)]);
    return;
  }
  if ("longpress" in step) {
    agentDevice(["longpress", ...step.longpress.map(String)]);
    return;
  }
  if ("swipe" in step) {
    agentDevice(["swipe", ...step.swipe.flat().map(String)]);
    return;
  }
  if ("fill" in step) {
    agentDevice(["fill", step.fill[0], step.fill[1]]);
    return;
  }
  if ("key" in step) {
    agentDevice(["keyboard", step.key]);
    return;
  }
  agentDevice(["wait", step.wait, String(WAIT_MS)]);
}

function launchArguments(flow: Flow, theme: Theme): ReadonlyArray<string> {
  if (flow.bundleId !== undefined) return [];
  const themeArguments = theme === "dark" ? ["-dark"] : [];
  return ["-demo", "-still", ...themeArguments, ...flow.arguments].flatMap((argument) => [
    "--launch-args",
    argument,
  ]);
}

function capture(udid: string, key: Screens.Capture, theme: Theme, outDir: string): string {
  const flow = FLOWS[key];
  agentDeviceStarting([
    "open",
    flow.bundleId ?? BUNDLE_ID,
    "--platform",
    "ios",
    "--udid",
    udid,
    "--relaunch",
    ...launchArguments(flow, theme),
  ]);
  pause(LAUNCH_SETTLE_MS);
  for (const step of flow.steps) {
    runStep(step);
    pause(SETTLE_MS);
  }
  const file = join(outDir, `${key}.png`);
  run("xcrun", ["simctl", "io", udid, "screenshot", file]);
  return file;
}

const app = resolve(process.argv[2] ?? "");
const onlyIndex = process.argv.indexOf("--only");
const only = onlyIndex === -1 ? undefined : process.argv[onlyIndex + 1];
const keys = Screens.CAPTURES.filter((key) => only === undefined || key === only);

const theme: Theme = Screens.THEME;
const outDir = join(Paths.captures, theme);
mkdirSync(outDir, { recursive: true });
const udid = findOrCreateDevice();
prepareDevice(udid, app, theme);
try {
  // A tap waits only 45 s for the XCTest runner; preparing it first waits out the queue.
  agentDeviceStarting(["prepare", "ios-runner", "--platform", "ios", "--udid", udid]);
  for (const key of keys) {
    console.log(capture(udid, key, theme, outDir));
  }
} finally {
  closeQuietly("agent-device", ["close", "--session", SESSION]);
  closeQuietly("xcrun", ["simctl", "shutdown", udid]);
}
