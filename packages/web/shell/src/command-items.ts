import type * as Link from "@seelater/contracts-domain/link";

export type ActionId = "inbox" | "open-now" | "settings" | "copy-connector";

export interface ActionSpec {
  readonly id: ActionId;
  readonly label: string;
  readonly words: string;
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
  { id: "inbox", label: "Go to Inbox", words: "inbox links home saved" },
  { id: "open-now", label: "Go to Open now", words: "open now tabs devices" },
  { id: "settings", label: "Go to Settings", words: "settings account preferences devices" },
  {
    id: "copy-connector",
    label: "Copy connector address",
    words: "copy connector address claude mcp",
  },
];

const matches = (action: ActionSpec, text: string): boolean => {
  const words = text.toLowerCase().split(/\s+/).filter(Boolean);
  const haystack = `${action.label} ${action.words}`.toLowerCase();
  return words.every((word) => haystack.includes(word));
};

export interface Input {
  readonly text: string;
  readonly savable: { readonly url: Link.Url; readonly label: string } | undefined;
  readonly links: ReadonlyArray<Link.Link>;
  readonly recents: ReadonlyArray<string>;
  readonly connector: boolean;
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
      .filter((action) => matches(action, text))
      .map((action) => ({ kind: "action" as const, action })),
  ];
};

export const sectionOf = (item: Item): string =>
  item.kind === "link"
    ? "Saved links"
    : item.kind === "action"
      ? "Actions"
      : item.kind === "recent"
        ? "Recent searches"
        : "Search";

export const step = (active: number, count: number, direction: 1 | -1): number => {
  if (count === 0) return -1;
  if (active < 0) return direction === 1 ? 0 : count - 1;
  return (active + direction + count) % count;
};
