import { describe, expect, it } from "vitest";
import * as Catalogs from "../src/catalogs.ts";
import * as I18n from "../src/i18n.ts";
import * as I18nText from "../src/i18n-text.ts";
import * as Translator from "../src/translator.ts";

const links = "{count, plural, one {# link} other {# links}}";
const ssylki = "{count, plural, one {# ссылка} few {# ссылки} many {# ссылок} other {# ссылки}}";

const withMessage = (language: string, text: string) =>
  Translator.make(language, { ...Catalogs.source, "shell.nav.inbox": text });

describe("match", () => {
  it("takes the first supported language, by its base", () => {
    expect(Catalogs.match(["pl-PL", "en-US"])).toBe("pl");
    expect(Catalogs.match(["de-DE", "ru"])).toBe("ru");
    expect(Catalogs.match(["EN-gb"])).toBe("en");
  });

  it("falls back to English", () => {
    expect(Catalogs.match(["de", "fr"])).toBe("en");
    expect(Catalogs.match([])).toBe("en");
  });
});

describe("Translator", () => {
  it("formats ICU plurals in each language", () => {
    expect(withMessage("en", links).t("shell.nav.inbox", { count: 1 })).toBe("1 link");
    expect(withMessage("en", links).t("shell.nav.inbox", { count: 3 })).toBe("3 links");
    const ru = withMessage("ru", ssylki);
    expect([1, 3, 5, 21].map((count) => ru.t("shell.nav.inbox", { count }))).toEqual([
      "1 ссылка",
      "3 ссылки",
      "5 ссылок",
      "21 ссылка",
    ]);
  });

  it("falls back to the English message for a missing key", () => {
    const partial = { ...Catalogs.source } as Record<string, string>;
    delete partial["shell.nav.inbox"];
    const translator = Translator.make("ru", partial as Catalogs.Messages);
    expect(translator.t("shell.nav.inbox")).toBe("Inbox");
  });

  it("formats relative times readably in every language", () => {
    expect(Translator.make("en", Catalogs.source).relative(-3, "minute")).toBe("3m ago");
    for (const language of Catalogs.languages) {
      const text = Translator.make(language, Catalogs.source).relative(-3, "minute");
      expect(text, language).not.toMatch(/^-/);
    }
  });

  it("names each language in itself", () => {
    expect(Catalogs.languages.map(Catalogs.nameOf)).toEqual(
      expect.arrayContaining(["English", "Русский", "Polski"]),
    );
  });
});

describe("I18n", () => {
  it("switches language with its catalog and reports the change", async () => {
    const changes: Array<string> = [];
    const i18n = await I18n.start(["en-US"], (translator) => changes.push(translator.language));
    expect(i18n.language).toBe("en");
    expect(i18n.t("shell.nav.inbox")).toBe("Inbox");

    await i18n.setLanguage("pl");
    expect(i18n.language).toBe("pl");
    expect(i18n.t("shell.nav.inbox")).toBe("Skrzynka");
    expect(changes).toEqual(["pl"]);
  });

  it("starts in the preferred language", async () => {
    const i18n = await I18n.start(["ru-RU"]);
    expect(i18n.t("shell.menu.settings")).toBe("Настройки");
  });

  it("is English outside an app", () => {
    expect(I18n.useI18n().t("auth.account.signOut")).toBe("Sign out");
  });
});

describe("I18nText parts", () => {
  it("splits a message around the places its slots go", () => {
    const translator = withMessage("en", "Paste {command} in {app}, then press {key}.");
    expect(
      I18nText.parts(translator, "shell.nav.inbox", ["command", "app"], { key: "Enter" }),
    ).toEqual([
      { text: "Paste " },
      { slot: "command" },
      { text: " in " },
      { slot: "app" },
      { text: ", then press Enter." },
    ]);
  });

  it("keeps a slot at either end", () => {
    const translator = withMessage("ru", "{app} открывает ссылку {link}");
    expect(I18nText.parts(translator, "shell.nav.inbox", ["app", "link"])).toEqual([
      { slot: "app" },
      { text: " открывает ссылку " },
      { slot: "link" },
    ]);
  });
});
