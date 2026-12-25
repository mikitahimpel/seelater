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

  const chromeManifest = async () => {
    const manifest = config.manifest;
    if (typeof manifest !== "function") throw new Error("manifest is not a function");
    return manifest({ ...wxtEnv, browser: "chrome", manifestVersion: 3 });
  };

  it("builds Chrome with an MV3 action, no container permission and the baked origin", async () => {
    vi.stubEnv("STASH_WEB_ORIGIN", "https://seelater.example.com/");
    const manifest = await chromeManifest();
    expect(manifest.action).toBeDefined();
    expect(manifest.browser_action).toBeUndefined();
    expect(manifest.permissions).not.toContain("contextualIdentities");
    expect(manifest.host_permissions).toEqual(["https://seelater.example.com/*"]);
    expect(Object.keys(manifest.commands ?? {})).toContain("_execute_action");
  });

  it("asks Chrome for every http(s) site when no origin is baked in", async () => {
    vi.stubEnv("STASH_WEB_ORIGIN", "");
    expect((await chromeManifest()).host_permissions).toEqual(["https://*/*", "http://*/*"]);
  });
});
