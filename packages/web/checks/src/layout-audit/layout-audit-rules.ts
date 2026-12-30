export interface Snapshot {
  readonly content: { readonly left: number; readonly right: number };
  readonly controls: ReadonlyArray<Control>;
  readonly blocks: ReadonlyArray<Block>;
  readonly gaps: ReadonlyArray<{ readonly label: string; readonly px: number }>;
  readonly groups: ReadonlyArray<{
    readonly kind: "card" | "row";
    readonly label: string;
    readonly edges: ReadonlyArray<{ readonly label: string; readonly left: number }>;
  }>;
  readonly rows: ReadonlyArray<{ readonly label: string; readonly height: number }>;
  readonly viewport: { readonly height: number; readonly header: number };
  readonly heroes: ReadonlyArray<{ readonly label: string; readonly height: number }>;
  readonly mono: ReadonlyArray<string>;
  readonly placeholders: ReadonlyArray<{
    readonly label: string;
    readonly text: string;
    readonly needs: number;
    readonly room: number;
  }>;
}

export interface Control {
  readonly label: string;
  readonly block: number;
  readonly top: number;
  readonly height: number;
  readonly hit: number;
  readonly row: boolean;
  readonly unsized?: boolean;
}

export interface Block {
  readonly label: string;
  readonly left: number | null;
  readonly right: number | null;
  readonly rightIsBox: boolean;
  readonly centered: boolean;
  readonly edges?: { readonly left: number; readonly right: number };
}

export interface Violation {
  readonly rule:
    | "height"
    | "hit area"
    | "row"
    | "left edge"
    | "right edge"
    | "card"
    | "row lines"
    | "row height"
    | "hero height"
    | "gap"
    | "mono"
    | "placeholder";
  readonly element: string;
  readonly detail: string;
}

export const controlHeights: ReadonlyArray<number> = [32, 36, 44];
export const minHitArea = 44;
export const spacingScale: ReadonlyArray<number> = [0, 4, 8, 12, 16, 24, 32, 48];
export const tolerance = 0.5;
export const nearEdge = 24;

const near = (a: number, b: number) => Math.abs(a - b) <= tolerance;
const px = (value: number) => `${Math.round(value * 10) / 10}px`;

const heights = (snapshot: Snapshot): Array<Violation> =>
  snapshot.controls
    .filter((control) => control.unsized !== true)
    .filter((control) => !controlHeights.some((height) => near(control.height, height)))
    .map((control) => ({
      rule: "height",
      element: control.label,
      detail: `${px(control.height)}, not one of ${controlHeights.join(" / ")}`,
    }));

const hitAreas = (snapshot: Snapshot): Array<Violation> =>
  snapshot.controls
    .filter((control) => control.hit < minHitArea - tolerance)
    .map((control) => ({
      rule: "hit area",
      element: control.label,
      detail: `${px(control.hit)} tall, phones need ${minHitArea}px`,
    }));

const rows = (snapshot: Snapshot): Array<Violation> => {
  const controls = snapshot.controls.filter((control) => !control.row);
  const found: Array<Violation> = [];
  controls.forEach((a, i) => {
    for (const b of controls.slice(i + 1)) {
      if (a.block !== b.block) continue;
      const overlap = Math.min(a.top + a.height, b.top + b.height) - Math.max(a.top, b.top);
      if (overlap <= Math.min(a.height, b.height) / 2) continue;
      const centre = (c: Control) => c.top + c.height / 2;
      if (!near(a.height, b.height) || !near(centre(a), centre(b))) {
        found.push({
          rule: "row",
          element: `${a.label} | ${b.label}`,
          detail: `heights ${px(a.height)} / ${px(b.height)}, centres ${px(centre(a))} / ${px(centre(b))}`,
        });
      }
    }
  });
  return found;
};

const edges = (snapshot: Snapshot): Array<Violation> =>
  snapshot.blocks
    .filter((block) => !block.centered)
    .flatMap((block): Array<Violation> => {
      const found: Array<Violation> = [];
      const content = block.edges ?? snapshot.content;
      if (block.left !== null && !near(block.left, content.left)) {
        found.push({
          rule: "left edge",
          element: block.label,
          detail: `starts at x+${px(block.left - content.left)} from the content edge`,
        });
      }
      if (block.right !== null) {
        const inset = content.right - block.right;
        if (inset < -tolerance || (block.rightIsBox && inset > tolerance && inset <= nearEdge)) {
          found.push({
            rule: "right edge",
            element: block.label,
            detail: `ends ${px(inset)} before the content edge`,
          });
        }
      }
      return found;
    });

const groups = (snapshot: Snapshot): Array<Violation> =>
  snapshot.groups.flatMap((group) => {
    const first = group.edges[0];
    if (first === undefined) return [];
    return group.edges
      .filter((edge) => !near(edge.left, first.left))
      .map((edge) => ({
        rule: group.kind === "card" ? ("card" as const) : ("row lines" as const),
        element: `${group.label} › ${edge.label}`,
        detail: `starts at x+${px(edge.left - first.left)} from ${first.label}`,
      }));
  });

export const rowHeightTolerance = 1;

const rowHeights = (snapshot: Snapshot): Array<Violation> => {
  const counts = new Map<number, number>();
  for (const row of snapshot.rows) {
    const key = Math.round(row.height);
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  const common = [...counts].sort((a, b) => b[1] - a[1] || a[0] - b[0])[0]?.[0];
  if (common === undefined) return [];
  return snapshot.rows
    .filter((row) => Math.abs(row.height - common) > rowHeightTolerance)
    .map((row) => ({
      rule: "row height",
      element: row.label,
      detail: `${px(row.height)} tall, the other rows are ${px(common)}`,
    }));
};

const heroHeights = (snapshot: Snapshot): Array<Violation> => {
  const room = snapshot.viewport.height - snapshot.viewport.header;
  return snapshot.heroes
    .filter((hero) => hero.height > room + tolerance)
    .map((hero) => ({
      rule: "hero height",
      element: hero.label,
      detail: `${px(hero.height)} tall, the window has ${px(room)} under the header`,
    }));
};

const gaps = (snapshot: Snapshot): Array<Violation> =>
  snapshot.gaps
    .filter((gap) => !spacingScale.some((step) => near(gap.px, step)))
    .map((gap) => ({
      rule: "gap",
      element: gap.label,
      detail: `${px(gap.px)}, not on the scale ${spacingScale.slice(1).join(" · ")}`,
    }));

const mono = (snapshot: Snapshot): Array<Violation> =>
  snapshot.mono.map((label) => ({
    rule: "mono",
    element: label,
    detail: "mono outside keys and the device code",
  }));

const placeholders = (snapshot: Snapshot): Array<Violation> =>
  snapshot.placeholders
    .filter((field) => field.needs > field.room + tolerance)
    .map((field) => ({
      rule: "placeholder",
      element: field.label,
      detail: `"${field.text}" needs ${px(field.needs)}, the field has ${px(field.room)}`,
    }));

export const audit = (
  snapshot: Snapshot,
  options: { readonly phone: boolean },
): Array<Violation> => [
  ...heights(snapshot),
  ...(options.phone ? hitAreas(snapshot) : []),
  ...rows(snapshot),
  ...edges(snapshot),
  ...groups(snapshot),
  ...rowHeights(snapshot),
  ...heroHeights(snapshot),
  ...gaps(snapshot),
  ...mono(snapshot),
  ...placeholders(snapshot),
];
