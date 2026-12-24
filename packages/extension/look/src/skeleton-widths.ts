export type Lane = "title" | "meta" | "summary" | "body";

const widths: Readonly<Record<Lane, ReadonlyArray<number>>> = {
  title: [78, 62, 86, 70, 55, 82],
  meta: [46, 38, 52, 42],
  summary: [92, 74, 84],
  body: [100],
};

export const percent = (lane: Lane, index: number): number => {
  const row = widths[lane];
  return row[Math.abs(Math.trunc(index)) % row.length] ?? 100;
};
