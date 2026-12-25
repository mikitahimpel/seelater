import { afterEach, describe, expect, it, vi } from "vitest";

const scope = globalThis as { browser?: unknown; chrome?: unknown };

const load = async () => {
  vi.resetModules();
  await import("../src/browser-global.ts");
};

afterEach(() => {
  delete scope.browser;
  delete scope.chrome;
});

describe("browser global", () => {
  it("aliases chrome as browser when only chrome exists", async () => {
    const chrome = { tabs: {} };
    scope.chrome = chrome;
    await load();
    expect(scope.browser).toBe(chrome);
  });

  it("keeps the browser a Firefox page already has", async () => {
    const firefox = { tabs: {} };
    scope.browser = firefox;
    scope.chrome = { tabs: {} };
    await load();
    expect(scope.browser).toBe(firefox);
  });
});
