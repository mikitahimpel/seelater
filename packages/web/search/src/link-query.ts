import * as Link from "@seelater/contracts-domain/link";
import * as Schema from "effect/Schema";

const isUrl = Schema.is(Link.Url);

const scheme = /^[a-z][a-z0-9+.-]*:(?!\d)/i;

const topLevel = /\.[a-z]{2,}$/i;

const looksLikeSite = (url: URL): boolean => topLevel.test(url.hostname) || url.port !== "";

export const url = (text: string): Link.Url | undefined => {
  const trimmed = text.trim();
  if (trimmed === "" || /\s/.test(trimmed)) return undefined;
  const hasScheme = scheme.test(trimmed);
  const candidate = hasScheme ? trimmed : `https://${trimmed}`;
  if (!isUrl(candidate) || !URL.canParse(candidate)) return undefined;
  if (!hasScheme && !looksLikeSite(new URL(candidate))) return undefined;
  return candidate;
};

export const label = (link: Link.Url): string => {
  const parsed = new URL(link);
  const host = parsed.hostname.replace(/^www\./, "");
  const path = parsed.pathname === "/" ? "" : parsed.pathname.replace(/\/$/, "");
  return `${host}${parsed.port === "" ? "" : `:${parsed.port}`}${path}`;
};
