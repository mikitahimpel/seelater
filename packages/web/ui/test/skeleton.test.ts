// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import Skeleton from "../src/skeleton/skeleton.vue";
import { percent } from "../src/skeleton/skeleton-widths";

describe("Skeleton", () => {
  it("varies widths by index and lane", () => {
    const titles = new Set([0, 1, 2, 3, 4, 5].map((index) => percent("title", index)));
    expect(titles.size).toBe(6);
    expect(percent("meta", 4)).toBe(percent("meta", 0));
  });

  it("is a hidden capsule bar in the skeleton fill", () => {
    const wrapper = mount(Skeleton, { props: { lane: "title", index: 1 } });
    expect(wrapper.attributes("aria-hidden")).toBe("true");
    expect(wrapper.attributes("style")).toContain("width: 62%");
    const bar = wrapper.element.firstElementChild;
    expect(bar?.classList.contains("rounded-full")).toBe(true);
    expect(bar?.classList.contains("bg-skeleton")).toBe(true);
  });

  it("keeps the caller's width when it gives no index", () => {
    const wrapper = mount(Skeleton, { props: { lane: "meta" }, attrs: { class: "w-32" } });
    expect(wrapper.attributes("style")).toBeUndefined();
    expect(wrapper.classes()).toContain("w-32");
  });
});
