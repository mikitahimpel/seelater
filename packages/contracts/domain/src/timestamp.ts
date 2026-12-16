import { Schema } from "effect";

export const Timestamp = Schema.DateTimeUtcFromString.pipe(
  Schema.annotateEncoded({ identifier: "Timestamp" }),
);
export type Timestamp = typeof Timestamp.Type;
