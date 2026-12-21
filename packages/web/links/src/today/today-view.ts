import type * as Link from "@seelater/contracts-domain/link";

export const maxPicks = 3;

export const orderPicks = (
  ids: ReadonlyArray<Link.LinkId>,
  links: ReadonlyArray<Link.Link>,
): ReadonlyArray<Link.Link> =>
  ids.flatMap((id) => {
    const found = links.find((link) => link.id === id);
    return found === undefined ? [] : [found];
  });

export const readCount = (picks: ReadonlyArray<Link.Link>): number =>
  picks.filter((link) => link.status !== "new").length;

export const progress = (picks: ReadonlyArray<Link.Link>): string =>
  `${readCount(picks)} of ${picks.length} read`;

export const allRead = (picks: ReadonlyArray<Link.Link>): boolean =>
  picks.length > 0 && readCount(picks) === picks.length;

export const greeting = (hour: number, name: string | undefined): string => {
  const part =
    hour < 5
      ? "Good evening"
      : hour < 12
        ? "Good morning"
        : hour < 18
          ? "Good afternoon"
          : "Good evening";
  return name === undefined || name.trim() === ""
    ? part
    : `${part}, ${name.trim().split(/\s+/)[0]}`;
};
