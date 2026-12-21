export type CoverKind = "photo" | "card" | "logo";

export type CoverFrame = "thumbnail" | "card" | "hero";

export type Treatment =
  | { readonly _tag: "fill" }
  | { readonly _tag: "fit"; readonly inset: number }
  | { readonly _tag: "centred"; readonly share: number }
  | { readonly _tag: "siteIcon"; readonly share: number }
  | { readonly _tag: "well" };

export interface CoverLayout {
  readonly treatment: Treatment;
  readonly frameAspect: number | null;
}

export const minimumPictureWidth = 200;
export const widestPictureRatio = 3;
export const thumbnailCornerShare = 0.22;
export const cardCornerRadius = 18;
export const heroCornerRadius = 28;
export const heroWellAspect = 2;
export const heroAspectRange = { min: 1, max: 2 } as const;
export const siteIconShare = 0.55;
export const minimumInset = 10;

const logoShare: Readonly<Record<CoverFrame, number>> = { thumbnail: 0.6, card: 0.4, hero: 0.3 };
const cardInset: Readonly<Record<CoverFrame, number>> = { thumbnail: 0, card: 0.06, hero: 0.06 };

export const acceptsPicture = (width: number | null, height: number | null): boolean => {
  if (width === null || height === null) return true;
  if (width < minimumPictureWidth || height <= 0) return false;
  return width / height <= widestPictureRatio && height / width <= widestPictureRatio;
};

export const cornerRadius = (frame: CoverFrame, side: number): number =>
  frame === "thumbnail"
    ? side * thumbnailCornerShare
    : frame === "card"
      ? cardCornerRadius
      : heroCornerRadius;

const heroAspect = (kind: CoverKind | null, pictureAspect: number): number =>
  kind === null || kind === "logo"
    ? heroWellAspect
    : Math.min(Math.max(pictureAspect, heroAspectRange.min), heroAspectRange.max);

export const layout = (
  kind: CoverKind | null,
  pictureAspect: number,
  frame: CoverFrame,
): CoverLayout => {
  const frameAspect = frame === "hero" ? heroAspect(kind, pictureAspect) : null;
  if (kind === null) return { treatment: { _tag: "well" }, frameAspect };
  if (kind === "photo") return { treatment: { _tag: "fill" }, frameAspect };
  if (kind === "card") {
    const treatment: Treatment =
      frame === "thumbnail"
        ? { _tag: "siteIcon", share: siteIconShare }
        : { _tag: "fit", inset: cardInset[frame] };
    return { treatment, frameAspect };
  }
  return { treatment: { _tag: "centred", share: logoShare[frame] }, frameAspect };
};

export const room = (
  frame: { readonly width: number; readonly height: number },
  inset: number,
): { readonly width: number; readonly height: number } => {
  const margin = Math.max(Math.min(frame.width, frame.height) * inset, minimumInset);
  return {
    width: Math.max(frame.width - 2 * margin, 0),
    height: Math.max(frame.height - 2 * margin, 0),
  };
};

export const githubAvatar = (url: string): string | null => {
  if (!URL.canParse(url)) return null;
  const parsed = new URL(url);
  if (parsed.hostname !== "github.com") return null;
  const owner = parsed.pathname.split("/")[1];
  return owner === undefined || owner === "" || !/^[A-Za-z0-9-]+$/.test(owner)
    ? null
    : `https://github.com/${owner}.png?size=160`;
};
