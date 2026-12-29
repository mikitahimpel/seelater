import * as Link from "@seelater/contracts-domain/link";
import * as DateTime from "effect/DateTime";
import * as Schema from "effect/Schema";
import { describe, expect, it } from "vitest";
import * as LinkDays from "../src/list/link-days.ts";
import * as Fixtures from "./fixtures.ts";
import * as Translator from "@seelater/web-i18n/translator";
import * as Catalogs from "@seelater/web-i18n/catalogs";

const decode = Schema.decodeUnknownSync(Link.Link);
const at = (id: string, createdAt: string): Link.Link => decode(Fixtures.link(id, { createdAt }));

const utc = DateTime.zoneMakeNamedUnsafe("UTC");
const now = DateTime.makeUnsafe("2026-10-27T10:00:00.000Z");

describe("groupByDay", () => {
  it("groups newest-first links by day as Today, Yesterday and dates", () => {
    const groups = LinkDays.groupByDay(
      [
        at("a", "2026-10-27T09:00:00.000Z"),
        at("b", "2026-10-27T00:00:00.000Z"),
        at("c", "2026-10-26T23:59:59.000Z"),
        at("d", "2026-10-20T08:00:00.000Z"),
        at("e", "2025-12-31T08:00:00.000Z"),
      ],
      now,
      utc,
      Translator.english,
    );
    expect(groups.map((group) => [group.label, group.links.map((link) => link.id)])).toEqual([
      ["Today", ["a", "b"]],
      ["Yesterday", ["c"]],
      ["Tue, Oct 20", ["d"]],
      ["Wed, Dec 31, 2025", ["e"]],
    ]);
  });

  it("splits days in the given time zone", () => {
    const tokyo = DateTime.zoneMakeNamedUnsafe("Asia/Tokyo");
    const groups = LinkDays.groupByDay(
      [at("a", "2026-10-26T23:30:00.000Z")],
      now,
      tokyo,
      Translator.english,
    );
    expect(groups.map((group) => group.label)).toEqual(["Today"]);
  });

  it("names the days in the chosen language", async () => {
    const ru = Translator.make("ru", await Catalogs.load("ru"));
    const links = [at("a", "2026-10-27T09:00:00.000Z"), at("d", "2026-10-20T08:00:00.000Z")];
    const groups = LinkDays.groupByDay(links, now, utc, ru);
    expect(groups.map((group) => group.label)).toEqual(["Сегодня", "вт, 20 окт."]);
  });

  it("keys days in the zone across a daylight-saving change", () => {
    const warsaw = DateTime.zoneMakeNamedUnsafe("Europe/Warsaw");
    expect(LinkDays.lastDays(now, warsaw, 4)).toEqual([
      "2026-10-24",
      "2026-10-25",
      "2026-10-26",
      "2026-10-27",
    ]);
    expect(LinkDays.dayKey(DateTime.makeUnsafe("2026-10-26T23:30:00.000Z"), warsaw)).toBe(
      "2026-10-27",
    );
    expect(LinkDays.dayKey(DateTime.makeUnsafe("2026-10-24T21:59:00.000Z"), warsaw)).toBe(
      "2026-10-24",
    );
  });

  it("returns no groups for no links", () => {
    expect(LinkDays.groupByDay([], now, utc, Translator.english)).toEqual([]);
  });
});
