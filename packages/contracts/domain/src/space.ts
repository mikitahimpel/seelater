import { Schema } from "effect";

export const SpaceName = Schema.Trim.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(200)),
  Schema.annotateEncoded({ identifier: "SpaceName" }),
);
export type SpaceName = typeof SpaceName.Type;

export const SpaceColor = Schema.Literals([
  "grey",
  "blue",
  "red",
  "yellow",
  "green",
  "pink",
  "purple",
  "cyan",
  "orange",
]).annotate({ identifier: "SpaceColor" });
export type SpaceColor = typeof SpaceColor.Type;

export const Space = Schema.Struct({
  name: SpaceName,
  color: Schema.optionalKey(SpaceColor),
}).annotate({ identifier: "Space" });
export type Space = typeof Space.Type;

export const SpaceSummary = Schema.Struct({
  ...Space.fields,
  linkCount: Schema.Int.pipe(Schema.check(Schema.isGreaterThanOrEqualTo(0))),
}).annotate({ identifier: "SpaceSummary" });
export type SpaceSummary = typeof SpaceSummary.Type;
