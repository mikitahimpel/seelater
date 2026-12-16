import { describe, expect, it } from "vitest";
import * as BuildOrigin from "../src/build-origin.ts";

describe("build-time origin", () => {
  it.each([
    ["https://seelater.example.com", "https://seelater.example.com"],
    ["https://seelater.example.com/", "https://seelater.example.com"],
    ["  http://localhost:8791/connect  ", "http://localhost:8791"],
    ["seelater.example.com", ""],
    ["ftp://seelater.example.com", ""],
    ["https://", ""],
    ["", ""],
    [undefined, ""],
  ])("normalizes %j", (value, origin) => {
    expect(BuildOrigin.normalize(value)).toBe(origin);
  });

  it("defines the origin for the bundle, as a JSON string", () => {
    expect(BuildOrigin.define({ STASH_WEB_ORIGIN: "https://seelater.example.com/" })).toEqual({
      "import.meta.env.STASH_WEB_ORIGIN": '"https://seelater.example.com"',
    });
    expect(BuildOrigin.define({})).toEqual({ "import.meta.env.STASH_WEB_ORIGIN": '""' });
  });
});
