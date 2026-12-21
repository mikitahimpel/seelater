import { describe, expect, it } from "@effect/vitest";
import * as Testing from "@seelater/ext-platform/testing";
import * as ManagedRuntime from "effect/ManagedRuntime";
import * as Actions from "../src/save-all-and-close-actions.ts";
import * as SaveAllAndClose from "../src/save-all-and-close.ts";

const page = (id: number) =>
  Testing.tab({ id, url: `https://example.com/page/${id}`, title: `Page ${id}` });

describe("save all and close actions", () => {
  it("load answers the pending plan, or null when there is none", async () => {
    const withTarget = ManagedRuntime.make(
      Testing.make({
        tabs: [page(1), page(2)],
        storage: { [SaveAllAndClose.targetStorageKey]: { windowId: 1 } },
      }),
    );
    const plan = await Actions.make(withTarget).load();
    expect(plan?.entries.map((entry) => entry.tab.id)).toEqual([1, 2]);
    await withTarget.dispose();

    const without = ManagedRuntime.make(Testing.make({ tabs: [page(1)] }));
    expect(await Actions.make(without).load()).toBeNull();
    await without.dispose();
  });

  it("confirm answers null when nothing is pending", async () => {
    const runtime = ManagedRuntime.make(Testing.make({ tabs: [page(1)] }));
    expect(await Actions.make(runtime).confirm()).toBeNull();
    await runtime.dispose();
  });

  it("close forgets the target", async () => {
    const runtime = ManagedRuntime.make(
      Testing.make({
        tabs: [page(1)],
        storage: { [SaveAllAndClose.targetStorageKey]: { windowId: 1 } },
      }),
    );
    const actions = Actions.make(runtime);
    await actions.close();
    expect(await actions.load()).toBeNull();
    await runtime.dispose();
  });
});
