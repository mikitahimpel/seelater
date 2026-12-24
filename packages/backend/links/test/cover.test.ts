import { describe, expect, it } from "@effect/vitest";
import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import * as Cover from "../src/cover.ts";
import * as GetLink from "../src/details/get-link.ts";
import * as SaveLink from "../src/save/save-link.ts";
import * as LinksTestLayer from "./links-test-layer.ts";

describe("cover kind", () => {
  const cases: ReadonlyArray<readonly [string, number | null, number | null, Link.CoverKind]> = [
    ["https://example.com/photos/street.jpg", 1600, 900, "photo"],
    ["https://example.com/photos/street.jpg", null, null, "photo"],
    ["https://example.com/og/post-1.png", 1200, 630, "card"],
    ["https://opengraph.githubassets.com/abc/owner/repo", 1200, 600, "card"],
    ["https://example.com/assets/logo.png", 512, 512, "logo"],
    ["https://example.com/mark.svg", null, null, "logo"],
    ["https://avatars.githubusercontent.com/u/1?v=4", 460, 460, "logo"],
    ["https://example.com/thumb.jpg", 180, 180, "logo"],
    ["https://example.com/thumb.jpg", 320, 180, "photo"],
  ];
  it.each(cases)("%s %s×%s is %s", (url, width, height, kind) => {
    expect(Cover.kindOf(url, width, height)).toBe(kind);
  });

  it("is none without a picture", () => {
    expect(Cover.fromColumns(null, 100, 100)).toBeNull();
  });
});

describe("link cover", () => {
  it.effect("is read from the stored picture and its size", () =>
    Effect.gen(function* () {
      const saved = yield* SaveLink.saveLink(LinksTestLayer.user, {
        url: Link.Url.make("https://example.com/cover"),
      });
      expect(saved.cover ?? null).toBeNull();
      yield* D1Database.Database.use((db) =>
        db.run(
          D1Database.sql`UPDATE links SET image_url = 'https://example.com/og/cover.png',
            cover_width = 1200, cover_height = 630 WHERE id = ${saved.id}`,
        ),
      );
      const link = yield* GetLink.getLink(saved.id);
      expect(link.cover).toEqual({
        url: "https://example.com/og/cover.png",
        width: 1200,
        height: 630,
        kind: "card",
        edgeColor: null,
      });
    }).pipe(Effect.provide(LinksTestLayer.layer())),
  );
});
