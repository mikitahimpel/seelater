import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import CoverArt from "../src/cover/cover-art.vue";
import MediaThumb from "../src/media-row/media-thumb.vue";

const picture = "https://example.com/previews/a.png";

describe("CoverArt", () => {
  it("draws a well, never a letter, without a picture", () => {
    const wrapper = mount(CoverArt, { props: { url: "https://example.com/a" } });
    expect(wrapper.attributes("data-treatment")).toBe("well");
    expect(wrapper.find("[data-slot=cover-well]").exists()).toBe(true);
    expect(wrapper.text()).toBe("");
  });

  it("seeds the well by host", () => {
    const a = mount(CoverArt, { props: { url: "https://example.com/a" } });
    const b = mount(CoverArt, { props: { url: "https://example.org/a" } });
    const same = mount(CoverArt, { props: { url: "https://example.com/other" } });
    const turn = (w: typeof a) => w.find("rect").attributes("transform");
    expect(turn(a)).toBe(turn(same));
    expect(turn(a)).not.toBe(turn(b));
  });

  it.each([
    ["photo", "fill"],
    ["card", "siteIcon"],
    ["logo", "centred"],
  ] as const)("a %s thumbnail uses the %s treatment", (kind, treatment) => {
    const wrapper = mount(CoverArt, {
      props: { src: picture, kind, width: 800, height: 600, url: "https://example.com/a" },
    });
    expect(wrapper.attributes("data-treatment")).toBe(treatment);
  });

  it("fits a card whole on its edge colour", () => {
    const wrapper = mount(CoverArt, {
      props: {
        src: picture,
        kind: "card",
        width: 800,
        height: 400,
        edgeColor: "#f1ede6",
        frame: "card",
      },
    });
    expect(wrapper.attributes("data-treatment")).toBe("fit");
    expect(wrapper.find("[data-slot=cover-card]").attributes("style")).toContain("#f1ede6");
    expect(wrapper.find("img").classes()).toContain("object-contain");
  });

  it("falls back to the well for a picture that is too small or too wide", () => {
    const small = mount(CoverArt, {
      props: { src: picture, kind: "photo", width: 120, height: 90 },
    });
    const wide = mount(CoverArt, {
      props: { src: picture, kind: "photo", width: 2000, height: 500 },
    });
    expect(small.attributes("data-treatment")).toBe("well");
    expect(wide.attributes("data-treatment")).toBe("well");
  });

  it("falls back to the well when the picture fails to load", async () => {
    const wrapper = mount(CoverArt, {
      props: { src: picture, kind: "logo", width: 512, height: 512, url: "https://example.com/a" },
    });
    await wrapper.find("img").trigger("error");
    expect(wrapper.attributes("data-treatment")).toBe("well");
  });

  it("falls back to the well when the loaded picture is too small", async () => {
    const wrapper = mount(CoverArt, { props: { src: picture, kind: "logo", frame: "card" } });
    const image = wrapper.find("img").element as HTMLImageElement;
    Object.defineProperty(image, "naturalWidth", { value: 64 });
    Object.defineProperty(image, "naturalHeight", { value: 64 });
    await wrapper.find("img").trigger("load");
    expect(wrapper.attributes("data-treatment")).toBe("well");
  });
});

describe("MediaThumb covers", () => {
  it("uses the owner's avatar for a GitHub repository without a picture", () => {
    const wrapper = mount(MediaThumb, { props: { url: "https://github.com/example-owner/repo" } });
    expect(wrapper.find("[data-slot=media-cover-avatar]").exists()).toBe(true);
  });

  it("shows the owner's avatar for a GitHub link even when it has a picture", () => {
    const wrapper = mount(MediaThumb, {
      props: { url: "https://github.com/example-owner/repo", src: picture },
    });
    expect(wrapper.find("[data-slot=media-cover-avatar]").exists()).toBe(true);
  });

  it("passes the cover kind on", () => {
    const wrapper = mount(MediaThumb, {
      props: {
        src: picture,
        url: "https://example.com/a",
        cover: { kind: "logo", width: 512, height: 512, edgeColor: null },
      },
    });
    expect(wrapper.find("[data-slot=cover-art]").attributes("data-treatment")).toBe("centred");
  });
});
