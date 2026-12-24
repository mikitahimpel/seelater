import type * as Link from "@seelater/contracts-domain/link";

const logoPath = /(?:^|[/_.-])(?:logo|icon|favicon|avatar|apple-touch-icon)(?:[/_.-]|$)/i;
const cardPath = /(?:^|[/_.-])(?:og|opengraph|og-image|social|card|share)(?:[/_.-]|$)/i;
const avatarHosts = new Set(["avatars.githubusercontent.com"]);
const cardHosts = new Set(["opengraph.githubassets.com"]);
const smallestPhotoSide = 400;
const squareRatio = 1.15;

const hostOf = (url: string): string => (URL.canParse(url) ? new URL(url).hostname : "");

const pathOf = (url: string): string => (URL.canParse(url) ? new URL(url).pathname : "");

const isSmallSquare = (width: number | null, height: number | null): boolean =>
  width !== null &&
  height !== null &&
  Math.max(width, height) < smallestPhotoSide &&
  Math.max(width, height) / Math.max(1, Math.min(width, height)) < squareRatio;

export const kindOf = (
  url: string,
  width: number | null,
  height: number | null,
): Link.CoverKind => {
  const path = pathOf(url);
  if (avatarHosts.has(hostOf(url))) return "logo";
  if (path.endsWith(".svg") || logoPath.test(path) || isSmallSquare(width, height)) return "logo";
  if (cardHosts.has(hostOf(url)) || cardPath.test(path)) return "card";
  return "photo";
};

export const fromColumns = (
  imageUrl: Link.Url | null,
  width: number | null,
  height: number | null,
): Link.Cover | null =>
  imageUrl === null
    ? null
    : { url: imageUrl, width, height, kind: kindOf(imageUrl, width, height), edgeColor: null };
