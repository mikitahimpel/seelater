import * as Link from "@seelater/contracts-domain/link";
import * as Schema from "effect/Schema";
import { describe, expect, it } from "vitest";
import * as TodayView from "../src/today/today-view.ts";
import * as Fixtures from "./fixtures.ts";
import * as Translator from "@seelater/web-i18n/translator";

const decodeLink = Schema.decodeUnknownSync(Link.Link);
const link = (id: string, status: string) => decodeLink(Fixtures.link(id, { status }));

describe("today view", () => {
  it("keeps the digest's order and drops picks that no longer exist", () => {
    const ids = ["c", "a", "gone"].map((id) => Link.LinkId.make(id));
    const found = [link("a", "new"), link("b", "new"), link("c", "new")];
    expect(TodayView.orderPicks(ids, found).map((pick) => pick.id)).toEqual(["c", "a"]);
  });

  it("counts a pick as read once it is no longer new", () => {
    const picks = [link("a", "new"), link("b", "seen"), link("c", "done")];
    expect(TodayView.readCount(picks)).toBe(2);
    expect(TodayView.progress(picks, Translator.english)).toBe("2 of 3 read");
    expect(TodayView.allRead(picks)).toBe(false);
    expect(TodayView.allRead([link("a", "seen"), link("b", "done")])).toBe(true);
    expect(TodayView.allRead([])).toBe(false);
  });

  it.each([
    [3, "Good evening"],
    [5, "Good morning"],
    [11, "Good morning"],
    [12, "Good afternoon"],
    [17, "Good afternoon"],
    [18, "Good evening"],
    [23, "Good evening"],
  ])("greets at %s o'clock with %s", (hour, text) => {
    expect(TodayView.greeting(hour, undefined, Translator.english)).toBe(text);
  });

  it("greets by first name", () => {
    expect(TodayView.greeting(9, "Dana Example", Translator.english)).toBe("Good morning, Dana");
    expect(TodayView.greeting(9, "  ", Translator.english)).toBe("Good morning");
  });
});
