// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import * as SkeletonWidths from "../src/skeleton-widths.ts";
import Skeleton from "../src/skeleton.vue";

describe("Skeleton", () => {
  it("is hidden from assistive tech and sized by lane and index", () => {
    const wrapper = mount(Skeleton, { props: { lane: "meta", index: 1 } });
    expect(wrapper.attributes("aria-hidden")).toBe("true");
    expect(wrapper.attributes("style")).toContain(`width: ${SkeletonWidths.percent("meta", 1)}%`);
  });

  it("draws a tile with the given radius", () => {
    const wrapper = mount(Skeleton, { props: { shape: "tile", size: 44, radius: "22%" } });
    expect(wrapper.attributes("style")).toContain("width: 44px");
    expect(wrapper.attributes("style")).toContain("border-radius: 22%");
  });
});
