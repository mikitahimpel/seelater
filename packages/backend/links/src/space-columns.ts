import * as Space from "@seelater/contracts-domain/space";
import * as Schema from "effect/Schema";

export const key = (name: string): string => name.trim().toLowerCase();

const isSpaceName = Schema.is(Space.SpaceName);
const isSpaceColor = Schema.is(Space.SpaceColor);

export const fromColumns = (name: string | null, color: string | null): Space.Space | null => {
  if (name === null || !isSpaceName(name)) return null;
  return isSpaceColor(color) ? { name, color } : { name };
};
