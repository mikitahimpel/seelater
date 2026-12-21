import { afterEach, describe, expect, it, vi } from "vitest";
import * as ViewTransition from "../src/view-transition.ts";

type Start = (update: () => Promise<void>) => unknown;

const stub = (start: Start | undefined, reduced: boolean) => {
  vi.stubGlobal("document", start === undefined ? {} : { startViewTransition: start });
  vi.stubGlobal("matchMedia", () => ({ matches: reduced }));
};

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("view transitions", () => {
  it("are not started where the browser has none", () => {
    stub(undefined, false);
    expect(ViewTransition.supported()).toBe(false);
    expect(ViewTransition.begin()).toBeUndefined();
  });

  it("are not started when the user asks for reduced motion", () => {
    const start = vi.fn();
    stub(start, true);
    expect(ViewTransition.begin()).toBeUndefined();
    expect(start).not.toHaveBeenCalled();
  });

  it("hold the new page back until finish is called", async () => {
    let update: (() => Promise<void>) | undefined;
    stub((callback) => {
      update = callback;
      return {};
    }, false);
    const transition = ViewTransition.begin();
    expect(transition).toBeDefined();
    let settled = false;
    void update?.().then(() => (settled = true));
    await Promise.resolve();
    expect(settled).toBe(false);
    transition?.finish();
    await vi.waitFor(() => expect(settled).toBe(true));
  });
});
