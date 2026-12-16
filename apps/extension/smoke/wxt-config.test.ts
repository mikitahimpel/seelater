import { afterEach, describe, expect, it, vi } from "vitest";
import config from "../wxt.config.ts";

const wxtEnv = {
  mode: "production",
  command: "build",
  browser: "firefox",
  manifestVersion: 2,
} as const;

const viteDefine = async () => {
  const vite = typeof config.vite === "function" ? await config.vite(wxtEnv) : undefined;
  return vite?.define;
};

afterEach(() => {
  vi.unstubAllEnvs();
});

describe("wxt.config.ts", () => {
  it("takes the build-time origin from the environment", async () => {
    vi.stubEnv("STASH_WEB_ORIGIN", "https://seelater.example.com/");
    expect(await viteDefine()).toEqual({
      "import.meta.env.STASH_WEB_ORIGIN": '"https://seelater.example.com"',
    });
  });

  it("builds without an origin when the environment has none", async () => {
    vi.stubEnv("STASH_WEB_ORIGIN", "");
    expect(await viteDefine()).toEqual({ "import.meta.env.STASH_WEB_ORIGIN": '""' });
  });
});
