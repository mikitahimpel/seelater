import * as Locale from "@seelater/web-platform/locale";
import * as PlatformTesting from "@seelater/web-platform/testing";
import * as Context from "effect/Context";
import * as TranslatorAtom from "@seelater/web-i18n/translator-atom";
import * as Effect from "effect/Effect";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Layer from "effect/Layer";
import { nextTick, shallowRef } from "vue";
import type { RouteRecordNameGeneric } from "vue-router";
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
    const registry = AtomRegistry.make();
    const i18n = await AppI18n.start(registry, undefined, layer);
    expect(i18n.language).toBe("pl");
    expect(await Effect.runPromise(test.applied)).toBe("pl");
    expect(registry.get(TranslatorAtom.current).t("shell.nav.inbox")).toBe("Skrzynka");
  });

  it("falls back to English and stores a choice for the next visit", async () => {
    const { layer, locale, test } = await platform(["de-DE"]);
    const registry = AtomRegistry.make();
    const i18n = await AppI18n.start(registry, undefined, layer);
    expect(i18n.language).toBe("en");

    await i18n.setLanguage("ru");
    await vi.waitFor(async () => expect(await Effect.runPromise(test.applied)).toBe("ru"));
    expect(await Effect.runPromise(locale.preferred)).toEqual(["ru", "de-DE"]);
    expect(registry.get(TranslatorAtom.current).language).toBe("ru");
  });

  it("titles the tab by page and describes the app in the chosen language", async () => {
    const { layer, test } = await platform(["ru-RU"]);
    const route = shallowRef<RouteRecordNameGeneric>("links");
    const i18n = await AppI18n.start(AtomRegistry.make(), () => route.value, layer);
    const described = () => Effect.runPromise(test.described);
    await vi.waitFor(async () =>
      expect(await described()).toEqual({
        title: "Входящие · SeeLater",
        description: i18n.t("shell.document.description"),
      }),
    );

    route.value = "settings-devices";
    await nextTick();
    await vi.waitFor(async () => expect((await described())?.title).toBe("Настройки · SeeLater"));

    await i18n.setLanguage("pl");
    await vi.waitFor(async () => expect((await described())?.title).toBe("Ustawienia · SeeLater"));

    route.value = "link-details";
    await nextTick();
    await vi.waitFor(async () => expect((await described())?.title).toBe("SeeLater"));
    expect((await described())?.description).toBe(i18n.t("shell.document.description"));
  });
});
