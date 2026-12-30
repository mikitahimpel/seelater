import { describe, expect, it } from "@effect/vitest";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Locale from "../src/locale.ts";
import * as Testing from "../src/testing.ts";

const layer = (languages: ReadonlyArray<string>) =>
  Testing.layerLocale({ languages }).pipe(Layer.provideMerge(Testing.layerKeyValueStore));

describe("Locale (in memory)", () => {
  it.effect("prefers the browser's languages until a choice is stored", () =>
    Effect.gen(function* () {
      const locale = yield* Locale.Locale;
      expect(yield* locale.preferred).toEqual(["pl-PL", "en"]);

      yield* locale.choose("ru");
      expect(yield* locale.preferred).toEqual(["ru", "pl-PL", "en"]);
      expect(yield* (yield* Testing.TestLocale).applied).toBe("ru");
    }).pipe(Effect.provide(layer(["pl-PL", "en"]))),
  );

  it.effect("describes the page to the browser", () =>
    Effect.gen(function* () {
      const locale = yield* Locale.Locale;
      const head = { title: "Входящие · SeeLater", description: "Ссылки и вкладки" };
      yield* locale.describe(head);
      expect(yield* (yield* Testing.TestLocale).described).toEqual(head);
    }).pipe(Effect.provide(layer(["ru"]))),
  );

  it.effect("applies a language without storing it", () =>
    Effect.gen(function* () {
      const locale = yield* Locale.Locale;
      yield* locale.apply("pl");
      expect(yield* (yield* Testing.TestLocale).applied).toBe("pl");
      expect(yield* locale.preferred).toEqual(["en-US"]);
    }).pipe(Effect.provide(layer(["en-US"]))),
  );
});
