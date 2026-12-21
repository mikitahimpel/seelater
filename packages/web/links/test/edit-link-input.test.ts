import * as Link from "@seelater/contracts-domain/link";
import * as Schema from "effect/Schema";
import { describe, expect, it } from "vitest";
import * as EditLinkInput from "../src/details/edit-link-input.ts";
import * as Fixtures from "./fixtures.ts";

const decodeLink = Schema.decodeUnknownSync(Link.Link);
const link = decodeLink(Fixtures.link("a", { tags: ["economics", "video"] }));

describe("edit link input", () => {
  it("reads tags split by commas or lines, without #, once each", () => {
    const edited = EditLinkInput.parse("Title", "#economics, video\nreading, , economics");
    expect(edited.tags).toEqual(["economics", "video", "reading"]);
    expect(edited.rejected).toEqual([]);
  });

  it("rejects a tag that is too long", () => {
    const edited = EditLinkInput.parse("Title", `ok, ${"x".repeat(65)}`);
    expect(edited.tags).toEqual(["ok"]);
    expect(edited.rejected).toEqual(["x".repeat(65)]);
  });

  it("leaves the title out when empty or too long", () => {
    expect(EditLinkInput.parse("   ", "").title).toBeUndefined();
    expect(EditLinkInput.parse("x".repeat(1001), "").title).toBeUndefined();
    expect(EditLinkInput.parse("  A title ", "").title).toBe("A title");
  });

  it("shows the tags of a link as the text to edit", () => {
    expect(EditLinkInput.tagsText(link)).toBe("economics, video");
  });

  it("sees a change in the title or in the tags, and no change otherwise", () => {
    const same = EditLinkInput.parse(link.title ?? "", "economics, video");
    expect(EditLinkInput.changed(link, same)).toBe(false);
    expect(EditLinkInput.changed(link, EditLinkInput.parse("Another", "economics, video"))).toBe(
      true,
    );
    expect(EditLinkInput.changed(link, EditLinkInput.parse(link.title ?? "", "economics"))).toBe(
      true,
    );
    expect(EditLinkInput.changed(link, EditLinkInput.parse("", "economics, video"))).toBe(false);
  });
});
