import { describe, expect, it } from "vitest";
import * as BrowserIdentity from "../src/browser-identity.ts";

const chrome =
  "Mozilla/5.0 (Macintosh) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36";

describe("BrowserIdentity.detect", () => {
  it("names Chrome, Edge and Brave", () => {
    expect(BrowserIdentity.detect({ userAgent: chrome, brave: false })).toBe("chrome");
    expect(BrowserIdentity.detect({ userAgent: `${chrome} Edg/156.0.0.0`, brave: false })).toBe(
      "edge",
    );
    expect(BrowserIdentity.detect({ userAgent: chrome, brave: true })).toBe("brave");
  });

  it("takes anything that is not Chromium for Zen", () => {
    const firefox =
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:140.0) Gecko/20100101 Firefox/140.0";
    expect(BrowserIdentity.detect({ userAgent: firefox, brave: false })).toBe("zen");
  });
});
