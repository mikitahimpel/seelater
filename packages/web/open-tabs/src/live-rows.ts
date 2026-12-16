import type * as OpenTabsView from "./open-tabs-view.ts";

export interface Leaving {
  readonly tab: OpenTabsView.TabRow;
  readonly sectionId: string;
  readonly partId: string;
  readonly index: number;
}

export const places = (sections: ReadonlyArray<OpenTabsView.Section>): Map<string, Leaving> => {
  const at = new Map<string, Leaving>();
  for (const section of sections) {
    for (const part of section.windows) {
      part.tabs.forEach((tab, index) =>
        at.set(tab.key, { tab, sectionId: section.id, partId: part.id, index }),
      );
    }
  }
  return at;
};

export const left = (
  before: ReadonlyArray<OpenTabsView.Section>,
  now: ReadonlyArray<OpenTabsView.Section>,
): ReadonlyArray<Leaving> => {
  const kept = places(now);
  return [...places(before).values()].filter((place) => !kept.has(place.tab.key));
};

export const withLeaving = (
  sections: ReadonlyArray<OpenTabsView.Section>,
  leaving: ReadonlyArray<Leaving>,
): ReadonlyArray<OpenTabsView.Section> => {
  if (leaving.length === 0) return sections;
  const placeOf = (row: Leaving): Leaving | undefined => {
    const section = sections.find((s) => s.id === row.sectionId);
    if (section === undefined) return undefined;
    if (section.windows.some((part) => part.id === row.partId)) return row;
    const last = section.windows.at(-1);
    return last === undefined ? undefined : { ...row, partId: last.id, index: Infinity };
  };
  const byPart = new Map<string, Array<Leaving>>();
  for (const row of leaving) {
    const place = placeOf(row);
    if (place !== undefined) byPart.set(place.partId, [...(byPart.get(place.partId) ?? []), place]);
  }
  if (byPart.size === 0) return sections;
  return sections.map((section) => {
    if (!section.windows.some((part) => byPart.has(part.id))) return section;
    return {
      ...section,
      windows: section.windows.map((part) => {
        const rows = byPart.get(part.id);
        if (rows === undefined) return part;
        const tabs = [...part.tabs];
        for (const row of rows.toSorted((a, b) => a.index - b.index)) {
          if (!tabs.some((tab) => tab.key === row.tab.key)) {
            tabs.splice(Math.min(row.index, tabs.length), 0, row.tab);
          }
        }
        return { ...part, tabs };
      }),
    };
  });
};

export const parts =
  "[data-slot=compact-row], [data-slot=compact-row-label], [data-slot=group-header]";

export const slideMillis = 220;

export const measure = (root: Element): Map<Element, number> => {
  const tops = new Map<Element, number>();
  for (const part of root.querySelectorAll(parts)) tops.set(part, part.getBoundingClientRect().top);
  return tops;
};

export const slide = (root: Element, before: ReadonlyMap<Element, number>): void => {
  const moved: Array<HTMLElement> = [];
  for (const part of root.querySelectorAll<HTMLElement>(parts)) {
    const was = before.get(part);
    if (was === undefined) continue;
    const by = was - part.getBoundingClientRect().top;
    if (Math.abs(by) < 1) continue;
    part.style.transition = "none";
    part.style.transform = `translateY(${by}px)`;
    moved.push(part);
  }
  if (moved.length === 0) return;
  void root.getBoundingClientRect();
  for (const part of moved) {
    part.style.transition = `transform ${slideMillis}ms ease-out`;
    part.style.transform = "";
  }
  setTimeout(() => {
    for (const part of moved) part.style.transition = "";
  }, slideMillis + 50);
};
