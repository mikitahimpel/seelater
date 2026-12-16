import type * as Link from "@seelater/contracts-domain/link";
import * as Option from "effect/Option";

export interface ContentText {
  readonly title: Option.Option<string>;
  readonly description: Option.Option<string>;
  readonly author: Option.Option<string>;
  readonly imageUrl: Option.Option<string>;
  readonly imageSize?: Option.Option<{ readonly width: number; readonly height: number }>;
  readonly language: Option.Option<string>;
  readonly text: string;
  readonly source: "page" | "transcript" | "description" | "post" | "metadata";
  readonly post?: Link.LinkPost;
}

export const truncate = (text: string, maxLength: number): string => {
  if (text.length <= maxLength) return text;
  const cut = text.slice(0, maxLength);
  const space = cut.search(/\s\S*$/);
  return space > maxLength * 0.9 ? cut.slice(0, space) : cut;
};

export const maxImageUrlLength = 2_000;

export const resolveImageUrl = (reference: string, base: string): Option.Option<string> => {
  const trimmed = reference.trim();
  if (trimmed === "" || !URL.canParse(trimmed, base)) return Option.none();
  const url = new URL(trimmed, base);
  if (url.protocol !== "https:" && url.protocol !== "http:") return Option.none();
  return url.href.length > maxImageUrlLength ? Option.none() : Option.some(url.href);
};
