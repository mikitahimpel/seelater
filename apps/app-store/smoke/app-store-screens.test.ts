// Checks what the tool leaves in git: the headlines and the finished pictures.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const APP = join(import.meta.dirname, "..");
const MESSAGES = join(APP, "messages");
const SCREENSHOTS = join(APP, "screenshots");
const SOURCE_LANGUAGE = "en";

// The pixel sizes App Store Connect accepts for the two iPhone displays the set is made for.
const STORE_SIZES: Record<string, { width: number; height: number }> = {
  "6.9": { width: 1320, height: 2868 },
  "6.3": { width: 1206, height: 2622 },
};
// A headline is read in a thumbnail: two short lines at most. compose checks the real width.
const MAX_TITLE_LINES = 2;
const MAX_TITLE_LINE_LENGTH = 14;
// PNG colour types 4 and 6 carry alpha, which App Store Connect refuses.
const PNG_COLOUR_TYPES_WITH_ALPHA = new Set([4, 6]);
const PICTURE_NAME = /^(\d{2})-([a-z-]+)\.png$/;

type Messages = Record<string, { eyebrow: string; title: string }>;

// PNG IHDR: width and height as big-endian 32-bit integers at bytes 16 and 20, colour type at 25.
function readPngHeader(file: string): { width: number; height: number; colourType: number } {
  const bytes = readFileSync(file);
  return {
    width: bytes.readUInt32BE(16),
    height: bytes.readUInt32BE(20),
    colourType: bytes.readUInt8(25),
  };
}

function readMessages(language: string): Messages {
  return JSON.parse(readFileSync(join(MESSAGES, `${language}.json`), "utf8")) as Messages;
}

const languages = readdirSync(MESSAGES)
  .filter((file) => file.endsWith(".json"))
  .map((file) => file.replace(/\.json$/, ""));
const screens = Object.keys(readMessages(SOURCE_LANGUAGE));

describe.each(languages)("App Store screens in %s", (language) => {
  const messages = readMessages(language);

  it("has a headline for every screen of the source language and nothing else", () => {
    expect(Object.keys(messages).toSorted()).toEqual(screens.toSorted());
  });

  it.each(screens)("keeps the %s headline short", (screen) => {
    const lines = messages[screen]?.title.split("\n") ?? [];
    expect(lines.length).toBeLessThanOrEqual(MAX_TITLE_LINES);
    for (const line of lines) expect(line.length).toBeLessThanOrEqual(MAX_TITLE_LINE_LENGTH);
  });

  it.each(Object.keys(STORE_SIZES))(
    "has one opaque picture per screen for the %s display, numbered in order",
    (display) => {
      const dir = join(SCREENSHOTS, language, display);
      const files = readdirSync(dir).toSorted();
      const names = files.map((file) => PICTURE_NAME.exec(file));
      expect(
        names.every((name) => name !== null),
        files.join(", "),
      ).toBe(true);
      expect(names.map((name) => Number(name?.[1]))).toEqual(files.map((_, index) => index + 1));
      expect(names.map((name) => name?.[2]).toSorted()).toEqual(screens.toSorted());
      for (const file of files) {
        const header = readPngHeader(join(dir, file));
        expect({ width: header.width, height: header.height }, file).toEqual(STORE_SIZES[display]);
        expect(PNG_COLOUR_TYPES_WITH_ALPHA.has(header.colourType), file).toBe(false);
      }
    },
  );
});
