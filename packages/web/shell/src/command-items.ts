import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import * as Translator from "@seelater/web-i18n/translator";

export type ActionId = "inbox" | "open-now" | "settings" | "copy-connector";

export interface ActionSpec {
  readonly id: ActionId;
  readonly label: Catalogs.MessageKey;
  readonly words: Catalogs.MessageKey;
}

export type Item =
  | { readonly kind: "save"; readonly url: Link.Url; readonly label: string }
  | { readonly kind: "search"; readonly query: string }
  | { readonly kind: "link"; readonly link: Link.Link }
  | { readonly kind: "action"; readonly action: ActionSpec }
  | { readonly kind: "recent"; readonly query: string };

export const maxLinks = 5;
export const maxRecent = 5;
export const minSearchLength = 2;

export const actionSpecs: ReadonlyArray<ActionSpec> = [
  {
    id: "inbox",
    label: "shell.command.action.inbox",
    words: "shell.command.action.inbox.words",
  },
  {
    id: "open-now",
    label: "shell.command.action.openNow",
    words: "shell.command.action.openNow.words",
  },
  {
    id: "settings",
    label: "shell.command.action.settings",
    words: "shell.command.action.settings.words",
  },
  {
    id: "copy-connector",
    label: "shell.command.action.copyConnector",
    words: "shell.command.action.copyConnector.words",
  },
];

// English words match in every language, so a habit survives switching.
const haystackOf = (action: ActionSpec, translator: Translator.Translator): string =>
  [translator, Translator.english]
    .flatMap((each) => [each.t(action.label), each.t(action.words)])
    .join(" ")
    .toLocaleLowerCase(translator.language);

const matches = (action: ActionSpec, text: string, translator: Translator.Translator): boolean => {
  const words = text.toLocaleLowerCase(translator.language).split(/\s+/).filter(Boolean);
  const haystack = haystackOf(action, translator);
  return words.every((word) => haystack.includes(word));
};

export interface Input {
  readonly text: string;
  readonly savable: { readonly url: Link.Url; readonly label: string } | undefined;
  readonly links: ReadonlyArray<Link.Link>;
  readonly recents: ReadonlyArray<string>;
  readonly connector: boolean;
  readonly translator: Translator.Translator;
}

export const searchable = (text: string): boolean => text.trim().length >= minSearchLength;

export const build = (input: Input): ReadonlyArray<Item> => {
  const text = input.text.trim();
  const actions = actionSpecs.filter((action) => action.id !== "copy-connector" || input.connector);
  if (text === "") {
    return [
      ...actions.map((action) => ({ kind: "action" as const, action })),
      ...input.recents.slice(0, maxRecent).map((query) => ({ kind: "recent" as const, query })),
    ];
  }
  return [
    ...(input.savable === undefined ? [] : [{ kind: "save" as const, ...input.savable }]),
    ...(input.savable === undefined ? [{ kind: "search" as const, query: text }] : []),
    ...input.links.slice(0, maxLinks).map((link) => ({ kind: "link" as const, link })),
    ...actions
      .filter((action) => matches(action, text, input.translator))
      .map((action) => ({ kind: "action" as const, action })),
  ];
};

export const sectionOf = (item: Item): Catalogs.MessageKey =>
  item.kind === "link"
    ? "shell.command.section.links"
    : item.kind === "action"
      ? "shell.command.section.actions"
      : item.kind === "recent"
        ? "shell.command.section.recent"
        : "shell.command.section.search";

export const step = (active: number, count: number, direction: 1 | -1): number => {
  if (count === 0) return -1;
  if (active < 0) return direction === 1 ? 0 : count - 1;
  return (active + direction + count) % count;
};
