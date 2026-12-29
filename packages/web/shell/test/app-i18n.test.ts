import * as Locale from "@seelater/web-platform/locale";
import * as PlatformTesting from "@seelater/web-platform/testing";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import { describe, expect, it, vi } from "vitest";
import * as AppI18n from "../src/app-i18n.ts";

const platform = async (languages: ReadonlyArray<string>) => {
  const context = await Effect.runPromise(
    Layer.build(
      PlatformTesting.layerLocale({ languages }).pipe(
        Layer.provide(PlatformTesting.layerKeyValueStore),
      ),
    ).pipe(Effect.scoped),
  );
  return {
    layer: Layer.succeedContext(context),
    locale: Context.get(context, Locale.Locale),
    test: Context.get(context, PlatformTesting.TestLocale),
  };
};

describe("app language", () => {
  it("starts in the browser's language and marks the page with it", async () => {
    const { layer, test } = await platform(["pl-PL", "en"]);
    const i18n = await AppI18n.start(layer);
    expect(i18n.language).toBe("pl");
    expect(await Effect.runPromise(test.applied)).toBe("pl");
  });

  it("falls back to English and stores a choice for the next visit", async () => {
    const { layer, locale, test } = await platform(["de-DE"]);
    const i18n = await AppI18n.start(layer);
    expect(i18n.language).toBe("en");

    await i18n.setLanguage("ru");
    await vi.waitFor(async () => expect(await Effect.runPromise(test.applied)).toBe("ru"));
    expect(await Effect.runPromise(locale.preferred)).toEqual(["ru", "de-DE"]);
  });
});
