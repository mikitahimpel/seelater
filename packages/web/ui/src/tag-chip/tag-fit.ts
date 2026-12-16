export interface Measured {
  readonly line: number;
  readonly chips: ReadonlyArray<number>;
  readonly more: number | undefined;
  readonly total: number;
  readonly gap: number;
}

const moreWidth = 36;

export const count = (measured: Measured): number => {
  const { chips, gap, total } = measured;
  if (measured.line <= 0) return chips.length;
  const more = measured.more ?? moreWidth;
  let used = 0;
  let fits = 0;
  for (let n = 1; n <= chips.length; n++) {
    used += chips[n - 1]! + (n > 1 ? gap : 0);
    const rest = n < total ? gap + more : 0;
    if (used + rest > measured.line) break;
    fits = n;
  }
  return fits;
};
