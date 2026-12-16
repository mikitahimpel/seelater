export const parts =
  "[data-slot=link-day], [data-slot=link-row], [data-slot=group-header], [data-keep-place]";

const holder = (part: Element): Element | null => part.parentElement?.closest(parts) ?? null;

export const slideMillis = 220;

export const isInsert = (before: ReadonlyArray<string>, now: ReadonlyArray<string>): boolean => {
  if (before.length === 0 || now.length <= before.length) return false;
  let kept = 0;
  let above = false;
  for (const id of now) {
    if (id === before[kept]) kept++;
    else if (kept < before.length) above = true;
  }
  return kept === before.length && above;
};

export const measure = (root: Element): Map<Element, number> => {
  const tops = new Map<Element, number>();
  for (const part of root.querySelectorAll(parts)) tops.set(part, part.getBoundingClientRect().top);
  return tops;
};

export const slide = (root: Element, before: ReadonlyMap<Element, number>): void => {
  const moved: Array<HTMLElement> = [];
  const moves = new Map<Element, number>();
  for (const part of root.querySelectorAll<HTMLElement>(parts)) {
    const was = before.get(part);
    if (was !== undefined) moves.set(part, was - part.getBoundingClientRect().top);
  }
  for (const part of root.querySelectorAll<HTMLElement>(parts)) {
    const own = moves.get(part);
    if (own === undefined) continue;
    const outer = holder(part);
    const carried = outer !== null && root.contains(outer) ? (moves.get(outer) ?? 0) : 0;
    const by = Math.abs(carried) >= 1 ? own - carried : own;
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
