import { hasInjectionContext, inject, shallowRef, type App, type InjectionKey } from "vue";
import * as Catalogs from "./catalogs.ts";
import * as Translator from "./translator.ts";

/**
 * The app's current translator. Its methods read a reactive ref, so a template or `computed`
 * that calls them renders again when the language changes.
 */
export interface I18n extends Translator.Translator {
  readonly languages: ReadonlyArray<string>;
  readonly setLanguage: (language: string) => Promise<void>;
  readonly install: (app: App) => void;
}

const key: InjectionKey<I18n> = Symbol("@seelater/web-i18n");

export const make = (
  initial: Translator.Translator,
  onChange: (translator: Translator.Translator) => void = () => {},
): I18n => {
  const current = shallowRef(initial);
  const i18n: I18n = {
    get language() {
      return current.value.language;
    },
    languages: Catalogs.languages,
    t: (messageKey, values) => current.value.t(messageKey, values),
    number: (value, options) => current.value.number(value, options),
    date: (value, options) => current.value.date(value, options),
    relative: (value, unit) => current.value.relative(value, unit),
    list: (items, options) => current.value.list(items, options),
    compare: (a, b) => current.value.compare(a, b),
    setLanguage: async (language) => {
      const messages = await Catalogs.load(language);
      current.value = Translator.make(language, messages);
      onChange(current.value);
    },
    install: (app) => {
      app.provide(key, i18n);
    },
  };
  return i18n;
};

/** Starts in the matched language, its catalog loaded before the first render. */
export const start = async (
  preferred: ReadonlyArray<string>,
  onChange?: (translator: Translator.Translator) => void,
): Promise<I18n> => {
  const language = Catalogs.match(preferred);
  const messages = await Catalogs.load(language);
  return make(Translator.make(language, messages), onChange);
};

let fallback: I18n | undefined;

/** Outside an app with the plugin (a component test), English. */
export const useI18n = (): I18n => {
  const provided = hasInjectionContext() ? inject(key, undefined) : undefined;
  if (provided !== undefined) return provided;
  fallback ??= make(Translator.english);
  return fallback;
};
