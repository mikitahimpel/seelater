/// <reference types="vite/client" />
import english from "../messages/en.json" with { type: "json" };

/** English is the source: every other catalog has exactly its keys. */
export const sourceLanguage = "en";

export type MessageKey = keyof typeof english;

export type Messages = Readonly<Record<MessageKey, string>>;

export const source: Messages = english;

// A language is one file in `messages/`, named by its BCP 47 tag; English ships in the bundle.
const loaders: Readonly<Record<string, () => Promise<unknown>>> = import.meta.glob(
  ["../messages/*.json", "!../messages/en.json"],
  { import: "default" },
);

const languageOf = (path: string): string => path.slice(path.lastIndexOf("/") + 1, -".json".length);

const loaderByLanguage = new Map(
  Object.entries(loaders).map(([path, load]) => [languageOf(path), load] as const),
);

export const languages: ReadonlyArray<string> = [
  sourceLanguage,
  ...[...loaderByLanguage.keys()].filter((language) => language !== sourceLanguage).toSorted(),
];

export const isLanguage = (value: string): boolean => languages.includes(value);

export const load = async (language: string): Promise<Messages> => {
  if (language === sourceLanguage) return source;
  const loader = loaderByLanguage.get(language);
  if (loader === undefined) return source;
  return (await loader()) as Messages;
};

const baseOf = (tag: string): string => tag.toLowerCase().split("-")[0] ?? "";

/** The first supported language among the preferred tags, matched on the base language. */
export const match = (preferred: ReadonlyArray<string>): string => {
  for (const tag of preferred) {
    const exact = languages.find((language) => language.toLowerCase() === tag.toLowerCase());
    if (exact !== undefined) return exact;
    const base = languages.find((language) => baseOf(language) === baseOf(tag));
    if (base !== undefined) return base;
  }
  return sourceLanguage;
};

/** The language's name in itself ("Polski"), as a switcher lists it. */
export const nameOf = (language: string): string => {
  const name = new Intl.DisplayNames([language], { type: "language" }).of(language) ?? language;
  return name.charAt(0).toLocaleUpperCase(language) + name.slice(1);
};
