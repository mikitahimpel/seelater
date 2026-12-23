import * as Context from "effect/Context";
import * as Schedule from "effect/Schedule";

export interface Policy {
  readonly retrySchedule: Schedule.Schedule<unknown, unknown>;
  readonly retries: number;
  readonly maxRequeues: number;
}

export const metadataVersion = 2;

export const vectorVersion = 1;

export const defaultPolicy: Policy = {
  retrySchedule: Schedule.exponential("1 second").pipe(Schedule.jittered),
  retries: 2,
  maxRequeues: 5,
};

export const EnrichPolicy = Context.Reference<Policy>("@seelater/backend-enrichment/EnrichPolicy", {
  defaultValue: () => defaultPolicy,
});

export const replaceableImagePatterns = [
  "https://i.ytimg.com/vi/%/hqdefault.jpg",
  "https://pbs.twimg.com/media/%name=small",
] as const;

export const isReplaceableImage = (imageUrl: string): boolean =>
  replaceableImagePatterns.some((pattern) => {
    const [start = "", end = ""] = pattern.split("%");
    return imageUrl.startsWith(start) && imageUrl.endsWith(end);
  });
