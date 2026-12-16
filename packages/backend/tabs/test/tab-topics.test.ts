import { describe, expect, it } from "@effect/vitest";
import * as SaveLink from "@seelater/backend-links/save-link";
import * as Testing from "@seelater/backend-platform/testing";
import * as Link from "@seelater/contracts-domain/link";
import * as Tag from "@seelater/contracts-domain/tag";
import * as Effect from "effect/Effect";
import * as TabTopics from "../src/snapshots/tab-topics.ts";
import * as TabsTestLayer from "./tabs-test-layer.ts";

const saved = Link.Url.make("https://example.com/saved");
const unsaved = Link.Url.make("https://example.com/unsaved");

const save = SaveLink.saveLink(TabsTestLayer.user, {
  url: saved,
  tags: [Tag.TagName.make("cooking"), Tag.TagName.make("recipes")],
});

describe("tab topics", () => {
  it.effect("names a tab by the first tag of its saved link and leaves others out", () =>
    Effect.gen(function* () {
      yield* save;
      const topics = yield* TabTopics.topicsFor([saved, unsaved]);
      expect(topics).toEqual([{ url: saved, topic: "cooking" }]);
    }).pipe(Effect.provide(TabsTestLayer.layer)),
  );

  it.effect("does not use another user's links", () =>
    Effect.gen(function* () {
      yield* save;
      const topics = yield* TabTopics.topicsFor([saved]).pipe(Testing.as(Testing.member));
      expect(topics).toEqual([]);
    }).pipe(Effect.provide(TabsTestLayer.layer)),
  );

  it.effect("is empty for no tabs", () =>
    Effect.gen(function* () {
      expect(yield* TabTopics.topicsFor([])).toEqual([]);
    }).pipe(Effect.provide(TabsTestLayer.layer)),
  );
});
