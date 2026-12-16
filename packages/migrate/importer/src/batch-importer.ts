import * as Links from "@seelater/contracts-api/links";
import * as Link from "@seelater/contracts-domain/link";
import { Array as Arr, Console, Data, Duration, Effect, Option, Schedule, Schema } from "effect";
import type * as CraftExportParser from "@seelater/migrate-craft/craft-export-parser";
import type * as ZenSessionParser from "@seelater/migrate-zen/zen-session-parser";
import * as SeeLaterApiClient from "./seelater-api-client.ts";

export class BatchImportError extends Data.TaggedError("BatchImportError")<{
  readonly message: string;
}> {}

export interface Candidate {
  readonly url: string;
  readonly title: string | null;
}

export interface ImportSet {
  readonly links: ReadonlyArray<Link.SaveLinkInput>;
  readonly duplicates: number;
  readonly invalid: number;
}

export const defaultBatchSize = 100;

const maxTitleLength = 1000;

const decodeUrl = Schema.decodeUnknownOption(Link.Url);

const toTitle = (title: string | null): string | null => {
  const trimmed = title?.trim() ?? "";
  return trimmed === "" ? null : trimmed.slice(0, maxTitleLength);
};

export const collect = (candidates: Iterable<Candidate>): ImportSet => {
  const byUrl = new Map<Link.Url, string | null>();
  let duplicates = 0;
  let invalid = 0;
  for (const candidate of candidates) {
    const url = decodeUrl(candidate.url.trim());
    if (Option.isNone(url)) {
      invalid++;
      continue;
    }
    const title = toTitle(candidate.title);
    if (byUrl.has(url.value)) {
      duplicates++;
      if (byUrl.get(url.value) === null) byUrl.set(url.value, title);
    } else {
      byUrl.set(url.value, title);
    }
  }
  const links = [...byUrl].map(([url, title]) => (title === null ? { url } : { url, title }));
  return { links, duplicates, invalid };
};

export const fromZenSession = (session: ZenSessionParser.ZenSession): ImportSet =>
  collect(session.windows.flatMap((window) => window.tabs));

export const fromCraftLinks = (links: ReadonlyArray<CraftExportParser.CraftLink>): ImportSet =>
  collect(links);

export const toBatches = (
  links: ReadonlyArray<Link.SaveLinkInput>,
  batchSize: number,
): ReadonlyArray<ReadonlyArray<Link.SaveLinkInput>> =>
  Arr.chunksOf(links, Math.min(Math.max(Math.trunc(batchSize), 1), Links.maxBatchSize));

export const printPlan = (set: ImportSet, batchSize: number): Effect.Effect<void> =>
  Console.log(
    [
      `links: ${set.links.length}`,
      `duplicates skipped: ${set.duplicates}`,
      `invalid skipped: ${set.invalid}`,
      `batches: ${toBatches(set.links, batchSize).length}`,
    ].join("\n"),
  );

export interface RetryOptions {
  readonly times: number;
  readonly baseDelay: Duration.Input;
}

export const defaultRetry: RetryOptions = { times: 5, baseDelay: "1 second" };

interface Failure {
  readonly _tag: string;
  readonly retryAfterSeconds?: number;
  readonly reason?: { readonly _tag: string; readonly response?: { readonly status: number } };
}

export const isTransient = (error: Failure): boolean => {
  if (error._tag === "RateLimited") return true;
  if (error._tag !== "HttpClientError" || error.reason === undefined) return false;
  const { reason } = error;
  return reason._tag === "TransportError" || (reason.response?.status ?? 0) >= 500;
};

const retrySchedule = (options: RetryOptions) =>
  Schedule.exponential(options.baseDelay).pipe(
    Schedule.jittered,
    Schedule.setInputType<Failure>(),
    Schedule.modifyDelay(({ input, duration }) =>
      Effect.succeed(
        input.retryAfterSeconds === undefined
          ? duration
          : Duration.max(duration, Duration.seconds(input.retryAfterSeconds)),
      ),
    ),
  );

export interface ImportOptions {
  readonly batchSize: number;
  readonly retry?: RetryOptions | undefined;
}

export interface ImportResult {
  readonly batches: number;
  readonly saved: number;
}

export const importLinks = (
  set: ImportSet,
  options: ImportOptions,
): Effect.Effect<ImportResult, BatchImportError, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const retry = options.retry ?? defaultRetry;
    const batches = toBatches(set.links, options.batchSize);
    let saved = 0;
    for (const [index, links] of batches.entries()) {
      const result = yield* client.links.saveBatch({ payload: { links } }).pipe(
        Effect.retry({ schedule: retrySchedule(retry), times: retry.times, while: isTransient }),
        Effect.mapError(
          (error) =>
            new BatchImportError({
              message:
                `batch ${index + 1}/${batches.length} failed (${error._tag}). ` +
                `Batches before it are stored; rerun the import to resume.`,
            }),
        ),
      );
      saved += result.links.length;
      yield* Console.log(`batch ${index + 1}/${batches.length}: ${result.links.length} saved`);
    }
    return { batches: batches.length, saved };
  });
