import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import type * as SearchRequest from "./search-request.ts";

export interface Known {
  readonly devices: ReadonlyArray<{ readonly id: string; readonly name: string }>;
  readonly spaces: ReadonlyArray<string>;
  readonly tags: ReadonlyArray<string>;
}

export const noKnown: Known = { devices: [], spaces: [], tags: [] };

export type ChipKind = "status" | "device" | "range" | "space" | "tag";

export interface Chip {
  readonly kind: ChipKind;
  readonly label: string;
}

export interface Intent {
  readonly q: string;
  readonly status: Link.LinkStatus | "";
  readonly device: string;
  readonly range: SearchRequest.Range | "";
  readonly space: string;
  readonly tag: string;
}

export const chipOrder: ReadonlyArray<ChipKind> = ["status", "device", "range", "space", "tag"];

const periods: ReadonlyArray<readonly [RegExp, SearchRequest.Range]> = [
  [/\b(?:in |from )?(?:the )?(?:last|past) (?:week|7 days)\b/i, "week"],
  [/\b(?:this|last|past) week\b/i, "week"],
  [/\b(?:in |from )?(?:the )?(?:last|past) (?:month|30 days)\b/i, "month"],
  [/\bthis month\b/i, "month"],
  [/\b(?:in |from )?(?:the )?(?:last|past) year\b/i, "year"],
  [/\bthis year\b/i, "year"],
];

const statuses: ReadonlyArray<readonly [RegExp, Link.LinkStatus]> = [
  [/\b(?:unread|unseen)\b|\bnew (?:links|ones)\b/i, "new"],
  [/\bseen\b/i, "seen"],
  [/\b(?:done|finished|archived)\b/i, "done"],
];

const squash = (text: string): string => text.replace(/\s+/g, " ").trim();

const take = (
  text: string,
  pattern: RegExp,
): { readonly rest: string; readonly matched: boolean } =>
  pattern.test(text)
    ? { rest: squash(text.replace(pattern, " ")), matched: true }
    : { rest: text, matched: false };

const deviceWords = (name: string): ReadonlyArray<string> =>
  name
    .toLowerCase()
    .split(/[^a-z0-9]+/)
    .filter((word) => word.length >= 3);

const escape = (text: string): string => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

const findDevice = (
  text: string,
  known: Known,
): { readonly rest: string; readonly id: string; readonly label: string } | undefined => {
  for (const device of known.devices) {
    const words = deviceWords(device.name);
    for (const word of words) {
      const pattern = new RegExp(`\\b(?:on |from )?(?:the |my )?${escape(word)}\\b`, "i");
      const lead = new RegExp(`\\b(?:on|from) (?:the |my )?${escape(word)}\\b`, "i");
      if (lead.test(text)) {
        return { rest: squash(text.replace(lead, " ")), id: device.id, label: device.name };
      }
      if (words.length > 0 && pattern.test(text) && word.length >= 4) {
        return { rest: squash(text.replace(pattern, " ")), id: device.id, label: device.name };
      }
    }
  }
  return undefined;
};

const findNamed = (
  text: string,
  names: ReadonlyArray<string>,
  tagged: boolean,
): { readonly rest: string; readonly name: string } | undefined => {
  for (const name of names) {
    const body = escape(name);
    const pattern = tagged
      ? new RegExp(`(?:^|\\s)#${body}(?=\\s|$)`, "i")
      : new RegExp(`\\b(?:in |from )?(?:the )?${body}(?: space)?\\b`, "i");
    if (pattern.test(text)) return { rest: squash(text.replace(pattern, " ")), name };
  }
  return undefined;
};

export const empty: Intent = { q: "", status: "", device: "", range: "", space: "", tag: "" };

export const parse = (text: string, known: Known): Intent => {
  let rest = squash(text);
  let intent: Intent = empty;

  for (const [pattern, range] of periods) {
    const found = take(rest, pattern);
    if (found.matched) {
      rest = found.rest;
      intent = { ...intent, range };
      break;
    }
  }

  for (const [pattern, status] of statuses) {
    const found = take(rest, pattern);
    if (found.matched) {
      rest = found.rest;
      intent = { ...intent, status };
      break;
    }
  }

  const device = findDevice(rest, known);
  if (device !== undefined) {
    rest = device.rest;
    intent = { ...intent, device: device.id };
  }

  const space = findNamed(rest, known.spaces, false);
  if (space !== undefined) {
    rest = space.rest;
    intent = { ...intent, space: space.name };
  }

  const tag = findNamed(rest, known.tags, true);
  if (tag !== undefined) {
    rest = tag.rest;
    intent = { ...intent, tag: tag.name };
  }

  return { ...intent, q: rest };
};

export const statusLabels: Readonly<Record<Link.LinkStatus, Catalogs.MessageKey>> = {
  new: "search.status.new",
  seen: "search.status.seen",
  done: "search.status.done",
};

const rangeLabels: Readonly<Record<SearchRequest.Range, Catalogs.MessageKey>> = {
  week: "search.range.week",
  month: "search.range.month",
  year: "search.range.year",
};

export const chips = (
  state: Pick<Intent, "status" | "device" | "range" | "space" | "tag">,
  known: Known,
  translator: Translator.Translator,
): ReadonlyArray<Chip> => [
  ...(state.status === ""
    ? []
    : [{ kind: "status" as const, label: translator.t(statusLabels[state.status]) }]),
  ...(state.device === ""
    ? []
    : [
        {
          kind: "device" as const,
          label:
            known.devices.find((device) => device.id === state.device)?.name ??
            translator.t("search.device"),
        },
      ]),
  ...(state.range === ""
    ? []
    : [{ kind: "range" as const, label: translator.t(rangeLabels[state.range]) }]),
  ...(state.space === "" ? [] : [{ kind: "space" as const, label: state.space }]),
  ...(state.tag === "" ? [] : [{ kind: "tag" as const, label: state.tag }]),
];

export const isEmpty = (intent: Intent): boolean =>
  intent.status === "" &&
  intent.device === "" &&
  intent.range === "" &&
  intent.space === "" &&
  intent.tag === "";
