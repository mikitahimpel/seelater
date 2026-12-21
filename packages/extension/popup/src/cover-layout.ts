import type * as Link from "@seelater/contracts-domain/link";

export type Frame = "thumbnail" | "card";

export type Mode = "fill" | "inset" | "logo";

export interface Source {
  readonly url: string;
  readonly mode: Mode;
  readonly edgeColor: string | null;
  readonly scale: number;
}

export const minWidth = 200;

export const maxAspect = 3;

export const insetScale = 0.88;

export const logoScale: Readonly<Record<Frame, number>> = { thumbnail: 0.6, card: 0.4 };

export const accepts = (cover: Link.Cover): boolean => {
  const { width, height } = cover;
  if (width !== null && width < minWidth) return false;
  if (width === null || height === null || height === 0) return true;
  return width / height <= maxAspect && height / width <= maxAspect;
};

const fromCover = (cover: Link.Cover, frame: Frame): Source | null => {
  if (!accepts(cover)) return null;
  switch (cover.kind) {
    case "photo":
      return { url: cover.url, mode: "fill", edgeColor: null, scale: 1 };
    case "card":
      return { url: cover.url, mode: "inset", edgeColor: cover.edgeColor, scale: insetScale };
    case "logo":
      return { url: cover.url, mode: "logo", edgeColor: cover.edgeColor, scale: logoScale[frame] };
  }
};

export const source = (
  cover: Link.Cover | null,
  imageUrl: string | null,
  frame: Frame,
): Source | null => {
  if (cover !== null) return fromCover(cover, frame);
  return imageUrl === null ? null : { url: imageUrl, mode: "fill", edgeColor: null, scale: 1 };
};
