import * as Context from "effect/Context";
import * as Schedule from "effect/Schedule";

export interface Policy {
  readonly retrySchedule: Schedule.Schedule<unknown, unknown>;
  readonly retries: number;
  readonly maxRequeues: number;
}

export const metadataVersion = 1;

export const vectorVersion = 1;

export const defaultPolicy: Policy = {
  retrySchedule: Schedule.exponential("1 second").pipe(Schedule.jittered),
  retries: 2,
  maxRequeues: 5,
};

export const EnrichPolicy = Context.Reference<Policy>("@seelater/backend-enrichment/EnrichPolicy", {
  defaultValue: () => defaultPolicy,
});
