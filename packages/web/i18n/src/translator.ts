import { IntlMessageFormat } from "intl-messageformat";
import * as Catalogs from "./catalogs.ts";

export type Values = Readonly<Record<string, string | number | Date>>;

export interface Translator {
  readonly language: string;
  readonly t: (key: Catalogs.MessageKey, values?: Values) => string;
  readonly number: (value: number, options?: Intl.NumberFormatOptions) => string;
  readonly date: (value: Date | number, options: Intl.DateTimeFormatOptions) => string;
  /** "3m ago", "in 2 days": a signed amount of one unit. */
  readonly relative: (value: number, unit: Intl.RelativeTimeFormatUnit) => string;
  readonly list: (items: ReadonlyArray<string>, options?: Intl.ListFormatOptions) => string;
  readonly compare: (a: string, b: string) => number;
}

// English reads well narrow ("3m ago"); in Russian narrow drops "ago" ("-3 мин"), so the rest
// use the short style.
const narrowRelativeTime: ReadonlySet<string> = new Set(["en"]);

const memoize = <A>(make: (key: string) => A): ((key: string) => A) => {
  const cache = new Map<string, A>();
  return (key) => {
    const hit = cache.get(key);
    if (hit !== undefined) return hit;
    const made = make(key);
    cache.set(key, made);
    return made;
  };
};

export const make = (language: string, messages: Catalogs.Messages): Translator => {
  const message = memoize((key) => {
    const text =
      messages[key as Catalogs.MessageKey] ?? Catalogs.source[key as Catalogs.MessageKey];
    // Messages are plain text: "<link>" in one is shown as it is, not read as a rich-text tag.
    return new IntlMessageFormat(text ?? key, language, undefined, { ignoreTag: true });
  });
  const numberFormat = memoize((options) => new Intl.NumberFormat(language, JSON.parse(options)));
  const dateFormat = memoize((options) => new Intl.DateTimeFormat(language, JSON.parse(options)));
  const relativeFormat = new Intl.RelativeTimeFormat(language, {
    numeric: "auto",
    style: narrowRelativeTime.has(language) ? "narrow" : "short",
  });
  const listFormat = memoize((options) => new Intl.ListFormat(language, JSON.parse(options)));
  const collator = new Intl.Collator(language, { sensitivity: "base" });

  return {
    language,
    t: (key, values) => String(message(key).format(values)),
    number: (value, options = {}) => numberFormat(JSON.stringify(options)).format(value),
    date: (value, options) => dateFormat(JSON.stringify(options)).format(value),
    relative: (value, unit) => relativeFormat.format(value, unit),
    list: (items, options = {}) => listFormat(JSON.stringify(options)).format(items),
    compare: collator.compare,
  };
};

export const english: Translator = make(Catalogs.sourceLanguage, Catalogs.source);
