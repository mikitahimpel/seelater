// Fetches Apple's iPhone 17 Pro Max bezel into the cache.
// Apple's Design Resources licence allows mock-ups of apps for Apple platforms but not handing the
// bezel itself on, so it is downloaded on each machine and never committed.
import { execFileSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { join } from "node:path";
import * as Paths from "./paths.ts";

const DMG_URL = "https://devimages-cdn.apple.com/design/resources/download/Bezel-iPhone-17.dmg";
const PNG_IN_DMG = "PNG/iPhone 17 Pro Max/iPhone 17 Pro Max - Silver - Portrait.png";

export const file = join(Paths.bezel, "iphone-17-pro-max-silver.png");

// The bezel picture is 1470 x 3000 with the screen (1320 x 2868) at 75, 66.
export const geometry = {
  width: 1470,
  height: 3000,
  screenLeft: 75,
  screenTop: 66,
  screenWidth: 1320,
  screenHeight: 2868,
} as const;

export function ensure(): string {
  if (existsSync(file)) return file;
  mkdirSync(Paths.bezel, { recursive: true });
  const work = mkdtempSync(join(Paths.bezel, "download-"));
  const dmg = join(work, "bezel.dmg");
  const mount = join(work, "mount");
  try {
    execFileSync("curl", ["-sSfL", "-o", dmg, DMG_URL], { stdio: "inherit" });
    // The image asks to accept its licence; `yes` answers it.
    execFileSync(
      "sh",
      ["-c", 'yes | hdiutil attach -nobrowse -readonly -mountpoint "$1" "$2"', "-", mount, dmg],
      {
        stdio: "ignore",
      },
    );
    try {
      copyFileSync(join(mount, PNG_IN_DMG), file);
    } finally {
      execFileSync("hdiutil", ["detach", mount], { stdio: "ignore" });
    }
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
  return file;
}
