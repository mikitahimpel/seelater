export const wide = 16 / 9;
export const tall = 9 / 16;

export const coverMin = 1.3;
export const coverMax = 2.1;

export const maxBoxRatio = 3;

export const maxHeight = "min(70vh, 640px)";

export const ratio = (
  width: number | null | undefined,
  height: number | null | undefined,
): number | undefined =>
  typeof width !== "number" ||
  typeof height !== "number" ||
  !Number.isFinite(width) ||
  !Number.isFinite(height) ||
  width <= 0 ||
  height <= 0
    ? undefined
    : width / height;

export const fit = (ratio: number, box: number = wide): "cover" | "contain" => {
  const relative = (ratio / box) * wide;
  return relative < coverMin || relative > coverMax ? "contain" : "cover";
};

export const box = (ratio: number | undefined): number =>
  ratio === undefined ? wide : Math.min(maxBoxRatio, ratio);

export const maxUpscale = 1.5;
export const sharpWidth = 1200;
