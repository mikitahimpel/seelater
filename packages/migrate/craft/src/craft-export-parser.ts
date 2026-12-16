import { Data, Effect, FileSystem, Path } from "effect";

export class CraftExportError extends Data.TaggedError("CraftExportError")<{
  readonly message: string;
}> {}

export interface CraftLinkSource {
  readonly path: string;
  readonly document: string;
  readonly headings: ReadonlyArray<string>;
  readonly context: string | null;
}

export interface CraftLinkOccurrence extends CraftLinkSource {
  readonly url: string;
  readonly title: string | null;
}

export interface CraftLink {
  readonly url: string;
  readonly title: string | null;
  readonly sources: ReadonlyArray<CraftLinkSource>;
}

export interface CraftDocument {
  readonly path: string;
  readonly markdown: string;
}

const urlPattern = String.raw`https?:\/\/(?:[^\s()<>]|\([^\s()<>]*\))+`;
const markdownLinkPattern = new RegExp(
  String.raw`(!?)\[((?:[^\[\]]|\[[^\[\]]*\])*)\]\(\s*<?(${urlPattern})>?(?:\s+(?:"[^"]*"|'[^']*'))?\s*\)`,
  "gi",
);
const autolinkPattern = new RegExp(String.raw`<(${urlPattern})>`, "gi");
const bareUrlPattern = /https?:\/\/[^\s<>"'`]+/gi;
const headingPattern = /^ {0,3}(#{1,6})\s+(.*?)(?:\s+#+)?\s*$/;
const fencePattern = /^ {0,3}(`{3,}|~{3,})/;
const fenceClosePattern = /^ {0,3}(`{3,}|~{3,})\s*$/;
const inlineCodePattern = /(`+)[^`]*?\1/g;
const removed = "\u0000";

const trimBareUrl = (url: string): string => {
  let end = url.length;
  for (;;) {
    const last = url[end - 1];
    if (last === undefined) break;
    if (".,;:!?*_~'\"".includes(last)) {
      end--;
      continue;
    }
    const open = last === ")" ? "(" : last === "]" ? "[" : null;
    if (open !== null) {
      const head = url.slice(0, end);
      if (head.split(open).length < head.split(last).length) {
        end--;
        continue;
      }
    }
    break;
  }
  return url.slice(0, end);
};

const normalizeUrl = (raw: string): string | null => {
  if (!URL.canParse(raw)) return null;
  const url = new URL(raw);
  if (url.protocol !== "http:" && url.protocol !== "https:") return null;
  if (url.hostname === "") return null;
  return url.href;
};

const stripInlineMarkdown = (text: string): string =>
  text
    .replace(/(\*\*|__|\*|_|~~)(.+?)\1/g, "$2")
    .replace(/\s+/g, " ")
    .trim();

const nonEmpty = (value: string): string | null => {
  const trimmed = value.trim();
  return trimmed === "" ? null : trimmed;
};

const fileTitle = (path: string): string => {
  const name = path.split("/").pop() ?? path;
  return name.replace(/\.md$/i, "");
};

interface LineLink {
  readonly url: string;
  readonly title: string | null;
}

const parseLine = (line: string): { links: ReadonlyArray<LineLink>; context: string | null } => {
  const links: Array<LineLink> = [];
  let rest = line.replace(inlineCodePattern, " ");

  rest = rest.replace(markdownLinkPattern, (_match, bang: string, text: string, url: string) => {
    const label = stripInlineMarkdown(text);
    const prose = label.replace(bareUrlPattern, removed);
    if (bang !== "!") {
      links.push({ url, title: nonEmpty(prose.replaceAll(removed, "")) === null ? null : label });
    }
    return prose;
  });
  rest = rest.replace(autolinkPattern, (_match, url: string) => {
    links.push({ url, title: null });
    return removed;
  });
  rest = rest.replace(bareUrlPattern, (match) => {
    const url = trimBareUrl(match);
    links.push({ url, title: null });
    return removed + match.slice(url.length);
  });

  const context = stripInlineMarkdown(
    rest
      .replace(/^\s*(?:>\s*)*(?:[-*+]|\d+[.)])?\s*(?:\[[ xX]\]\s*)?/, "")
      .replace(new RegExp(String.raw`^${removed}[\s:–—-]*`), "")
      .replace(new RegExp(String.raw`[\s:–—-]*${removed}[\s.,;:!?]*$`), "")
      .replaceAll(removed, " ")
      .replace(/[\s:–—-]+$/, ""),
  );
  return { links, context: nonEmpty(context) };
};

export const parseDocument = (document: CraftDocument): ReadonlyArray<CraftLinkOccurrence> => {
  const path = document.path.replace(/\\/g, "/");
  const lines = document.markdown.replace(/^﻿/, "").split(/\r?\n/);
  const occurrences: Array<CraftLinkOccurrence> = [];

  let title: string | null = null;
  let sawContent = false;
  const headings: Array<string | undefined> = [];
  let fence: string | null = null;

  for (const line of lines) {
    if (fence !== null) {
      const close = fenceClosePattern.exec(line);
      if (close !== null && close[1]!.startsWith(fence)) fence = null;
      continue;
    }
    const fenceMatch = fencePattern.exec(line);
    if (fenceMatch !== null) {
      fence = fenceMatch[1]!;
      continue;
    }

    const heading = headingPattern.exec(line);
    const parsed = parseLine(heading === null ? line : heading[2]!);
    if (heading !== null) {
      const level = heading[1]!.length;
      const text = parsed.context ?? "";
      if (level === 1 && title === null && !sawContent) {
        title = nonEmpty(text);
      } else {
        headings.length = level - 1;
        headings[level - 1] = nonEmpty(text) ?? undefined;
      }
    }
    if (line.trim() !== "") sawContent = true;

    for (const link of parsed.links) {
      const url = normalizeUrl(link.url);
      if (url === null) continue;
      occurrences.push({
        url,
        title: link.title,
        path,
        document: title ?? fileTitle(path),
        headings: headings.filter((h): h is string => h !== undefined),
        context: heading === null ? parsed.context : null,
      });
    }
  }
  return occurrences;
};

export const dedupe = (
  occurrences: ReadonlyArray<CraftLinkOccurrence>,
): ReadonlyArray<CraftLink> => {
  const byUrl = new Map<string, { title: string | null; sources: Array<CraftLinkSource> }>();
  for (const { url, title, ...source } of occurrences) {
    const known = byUrl.get(url);
    if (known === undefined) {
      byUrl.set(url, { title, sources: [source] });
    } else {
      known.title ??= title;
      known.sources.push(source);
    }
  }
  return [...byUrl].map(([url, { title, sources }]) => ({ url, title, sources }));
};

export const parseDocuments = (documents: ReadonlyArray<CraftDocument>): ReadonlyArray<CraftLink> =>
  dedupe(
    [...documents]
      .map((document) => ({ ...document, path: document.path.replace(/\\/g, "/") }))
      .sort((a, b) => (a.path < b.path ? -1 : a.path > b.path ? 1 : 0))
      .flatMap(parseDocument),
  );

export const parseExport = (
  directory: string,
): Effect.Effect<ReadonlyArray<CraftLink>, CraftExportError, FileSystem.FileSystem | Path.Path> =>
  Effect.gen(function* () {
    const fs = yield* FileSystem.FileSystem;
    const path = yield* Path.Path;
    const entries = yield* fs.readDirectory(directory, { recursive: true });
    const documents = yield* Effect.forEach(
      entries.filter((entry) => /\.md$/i.test(entry)),
      (entry) =>
        Effect.gen(function* () {
          const file = path.join(directory, entry);
          if ((yield* fs.stat(file)).type !== "File") return [];
          return [{ path: entry, markdown: yield* fs.readFileString(file) }];
        }),
      { concurrency: 8 },
    );
    return parseDocuments(documents.flat());
  }).pipe(Effect.mapError((error) => new CraftExportError({ message: error.message })));
