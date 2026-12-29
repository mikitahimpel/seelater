import * as I18n from "@seelater/web-i18n/i18n";
import type * as Translator from "@seelater/web-i18n/translator";
import * as TranslatorAtom from "@seelater/web-i18n/translator-atom";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Locale from "@seelater/web-platform/locale";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";

/**
 * The app's language: the stored choice, else the browser's languages matched to the catalogs,
 * else English. Its catalog is loaded before the app mounts; a new choice is stored and handed to
 * the atoms through `TranslatorAtom.current`.
 */
export const start = (
  registry: AtomRegistry.AtomRegistry,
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
    return i18n;
  }).pipe(Effect.provide(layer), Effect.runPromise);
