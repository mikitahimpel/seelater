import * as Catalogs from "@seelater/web-i18n/catalogs";
import * as I18n from "@seelater/web-i18n/i18n";
import type * as Translator from "@seelater/web-i18n/translator";
import * as TranslatorAtom from "@seelater/web-i18n/translator-atom";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Locale from "@seelater/web-platform/locale";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import { watchEffect } from "vue";
import type { RouteRecordNameGeneric } from "vue-router";

const brand = "SeeLater";

const pageNames: Readonly<Record<string, Catalogs.MessageKey>> = {
  today: "shell.nav.today",
  links: "shell.nav.inbox",
  "open-tabs": "shell.nav.openNow",
};

const pageName = (route: RouteRecordNameGeneric): Catalogs.MessageKey | undefined => {
  if (typeof route !== "string") return undefined;
  if (route === "settings" || route.startsWith("settings-")) return "shell.menu.settings";
  return pageNames[route];
};

/** The tab's title (the page's name where it has one) and the meta description. */
export const head = (
  translator: Translator.Translator,
  route: RouteRecordNameGeneric,
): Locale.Head => {
  const page = pageName(route);
  return {
    title:
      page === undefined
        ? brand
        : translator.t("shell.document.title", { page: translator.t(page) }),
    description: translator.t("shell.document.description"),
  };
};

/**
 * The app's language: the stored choice, else the browser's languages matched to the catalogs,
 * else English. Its catalog is loaded before the app mounts; a new choice is stored and handed to
 * the atoms through `TranslatorAtom.current`. The document's title and meta description follow
 * the language and the page (`route`); the share preview (`og:*` in index.html) stays English,
 * since the crawlers that read it run no script.
 */
export const start = (
  registry: AtomRegistry.AtomRegistry,
  route: () => RouteRecordNameGeneric = () => undefined,
  layer: Layer.Layer<Locale.Locale> = WebPlatform.layerLocale,
): Promise<I18n.I18n> =>
  Effect.gen(function* () {
    const locale = yield* Locale.Locale;
    const preferred = yield* locale.preferred;
    const changed = (translator: Translator.Translator) => {
      registry.set(TranslatorAtom.current, translator);
      Effect.runFork(locale.choose(translator.language));
    };
    const i18n = yield* Effect.promise(() => I18n.start(preferred, changed));
    registry.set(TranslatorAtom.current, i18n);
    yield* locale.apply(i18n.language);
    watchEffect(() => Effect.runFork(locale.describe(head(i18n, route()))));
    return i18n;
  }).pipe(Effect.provide(layer), Effect.runPromise);
