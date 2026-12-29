import * as I18n from "@seelater/web-i18n/i18n";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Locale from "@seelater/web-platform/locale";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";

/**
 * The app's language: the stored choice, else the browser's languages matched to the catalogs,
 * else English. Its catalog is loaded before the app mounts; a new choice is stored.
 */
export const start = (
  layer: Layer.Layer<Locale.Locale> = WebPlatform.layerLocale,
): Promise<I18n.I18n> =>
  Effect.gen(function* () {
    const locale = yield* Locale.Locale;
    const preferred = yield* locale.preferred;
    const choose = (language: string) => Effect.runFork(locale.choose(language));
    const i18n = yield* Effect.promise(() => I18n.start(preferred, choose));
    yield* locale.apply(i18n.language);
    return i18n;
  }).pipe(Effect.provide(layer), Effect.runPromise);
