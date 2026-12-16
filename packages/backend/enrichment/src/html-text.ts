import * as Option from "effect/Option";

export interface HtmlText {
  readonly title: Option.Option<string>;
  readonly description: Option.Option<string>;
  readonly lang: Option.Option<string>;
  readonly image: Option.Option<string>;
  readonly imageSize: Option.Option<{ readonly width: number; readonly height: number }>;
  readonly author: Option.Option<string>;
  readonly text: string;
}

const namedEntities: Readonly<Record<string, string>> = {
  amp: "&",
  lt: "<",
  gt: ">",
  quot: '"',
  apos: "'",
  nbsp: " ",
  ndash: "–",
  mdash: "—",
  hellip: "…",
  lsquo: "‘",
  rsquo: "’",
  ldquo: "“",
  rdquo: "”",
  laquo: "«",
  raquo: "»",
  copy: "©",
  reg: "®",
  trade: "™",
  middot: "·",
  bull: "•",
};

export const decodeEntities = (text: string): string =>
  text.replace(/&(#x[0-9a-f]+|#[0-9]+|[a-z]+);/gi, (match, ref: string) => {
    if (ref.startsWith("#")) {
      const code =
        ref[1] === "x" || ref[1] === "X" ? parseInt(ref.slice(2), 16) : Number(ref.slice(1));
      return Number.isInteger(code) && code > 0 && code <= 0x10ffff
        ? String.fromCodePoint(code)
        : match;
    }
    return namedEntities[ref.toLowerCase()] ?? match;
  });

const squash = (text: string) => text.replace(/\s+/g, " ").trim();

const nonEmpty = (text: string | undefined): Option.Option<string> => {
  const value = text === undefined ? "" : squash(decodeEntities(text));
  return value === "" ? Option.none() : Option.some(value);
};

export const maxAuthorLength = 100;

export const authorName = (value: string | undefined): Option.Option<string> =>
  nonEmpty(value).pipe(
    Option.filter(
      (name) => name.length <= maxAuthorLength && !/^https?:|^www\.|:\/\/|@/i.test(name),
    ),
  );

export const parseAttributes = (tag: string): Readonly<Record<string, string>> => {
  const attributes: Record<string, string> = {};
  const pattern = /([^\s"'=<>/]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g;
  const body = tag.replace(/^<\s*[^\s/>]+/, "");
  for (const match of body.matchAll(pattern)) {
    const name = match[1];
    if (name === undefined) continue;
    attributes[name.toLowerCase()] = match[2] ?? match[3] ?? match[4] ?? "";
  }
  return attributes;
};

const metaContent = (html: string): ReadonlyMap<string, string> => {
  const meta = new Map<string, string>();
  for (const [tag] of html.matchAll(/<meta\b[^>]*>/gi)) {
    const attributes = parseAttributes(tag);
    const key = (attributes["name"] ?? attributes["property"])?.toLowerCase();
    const content = attributes["content"];
    if (key !== undefined && content !== undefined && !meta.has(key)) meta.set(key, content);
  }
  return meta;
};

const inner = (html: string, tag: string): string | undefined =>
  new RegExp(`<${tag}\\b[^>]*>([\\s\\S]*?)</${tag}\\s*>`, "i").exec(html)?.[1];

const longest = (html: string, tag: string): string | undefined => {
  let best: string | undefined;
  for (const match of html.matchAll(
    new RegExp(`<${tag}\\b[^>]*>([\\s\\S]*?)</${tag}\\s*>`, "gi"),
  )) {
    const content = match[1] ?? "";
    if (best === undefined || content.length > best.length) best = content;
  }
  return best;
};

const dropped = [
  "head",
  "script",
  "style",
  "noscript",
  "template",
  "svg",
  "iframe",
  "object",
  "canvas",
  "nav",
  "header",
  "footer",
  "aside",
];

const blockTags =
  "address|article|aside|blockquote|br|dd|div|dl|dt|figcaption|figure|h[1-6]|hr|li|main|ol|p|pre|section|table|td|th|tr|ul";

export const toText = (html: string): string => {
  let text = html.replace(/<!--[\s\S]*?-->/g, " ");
  for (const tag of dropped) {
    text = text.replace(new RegExp(`<${tag}\\b[^>]*>[\\s\\S]*?</${tag}\\s*>`, "gi"), " ");
  }
  text = text
    .replace(/\s+/g, " ")
    .replace(new RegExp(`</?(?:${blockTags})\\b[^>]*>`, "gi"), "\n")
    .replace(/<[^>]*>/g, " ");
  return decodeEntities(text)
    .split("\n")
    .map(squash)
    .filter((line) => line !== "")
    .join("\n");
};

const dimension = (value: string | undefined): Option.Option<number> => {
  const parsed = Number.parseInt(value ?? "", 10);
  return Number.isInteger(parsed) && parsed > 0 ? Option.some(parsed) : Option.none();
};

const imageSize = (meta: ReadonlyMap<string, string>) =>
  Option.all({
    width: dimension(meta.get("og:image:width")),
    height: dimension(meta.get("og:image:height")),
  });

export const parse = (html: string): HtmlText => {
  const withoutComments = html.replace(/<!--[\s\S]*?-->/g, " ");
  const meta = metaContent(withoutComments);
  const htmlTag = /<html\b[^>]*>/i.exec(withoutComments)?.[0];
  const region =
    longest(withoutComments, "article") ??
    inner(withoutComments, "main") ??
    inner(withoutComments, "body") ??
    withoutComments;
  return {
    title: nonEmpty(inner(withoutComments, "title")).pipe(
      Option.orElse(() => nonEmpty(meta.get("og:title"))),
    ),
    description: nonEmpty(meta.get("description")).pipe(
      Option.orElse(() => nonEmpty(meta.get("og:description"))),
      Option.orElse(() => nonEmpty(meta.get("twitter:description"))),
    ),
    image: nonEmpty(meta.get("og:image")).pipe(
      Option.orElse(() => nonEmpty(meta.get("og:image:secure_url"))),
      Option.orElse(() => nonEmpty(meta.get("og:image:url"))),
      Option.orElse(() => nonEmpty(meta.get("twitter:image"))),
      Option.orElse(() => nonEmpty(meta.get("twitter:image:src"))),
    ),
    imageSize: imageSize(meta),
    author: authorName(meta.get("author")).pipe(
      Option.orElse(() => authorName(meta.get("article:author"))),
      Option.orElse(() => authorName(meta.get("og:article:author"))),
    ),
    lang: nonEmpty(htmlTag === undefined ? undefined : parseAttributes(htmlTag)["lang"]),
    text: toText(region),
  };
};
