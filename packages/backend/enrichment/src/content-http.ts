import * as Cause from "effect/Cause";
import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as HttpClient from "effect/http/HttpClient";
import * as HttpClientError from "effect/http/HttpClientError";
import * as Schedule from "effect/Schedule";

export interface Policy {
  readonly timeout: Duration.Input;
  readonly retrySchedule: Schedule.Schedule<unknown, ContentFetchError>;
  readonly retries: number;
  readonly maxTextLength: number;
}

export const defaultPolicy: Policy = {
  timeout: "10 seconds",
  retrySchedule: Schedule.exponential("500 millis").pipe(Schedule.jittered),
  retries: 2,
  maxTextLength: 100_000,
};

export const FetchPolicy = Context.Reference<Policy>("@seelater/backend-enrichment/FetchPolicy", {
  defaultValue: () => defaultPolicy,
});

export class ContentFetchError extends Data.TaggedError("ContentFetchError")<{
  readonly url: string;
  readonly reason:
    | "Timeout"
    | "Transport"
    | "Status"
    | "Decode"
    | "UnsupportedContentType"
    | "Blocked";
  readonly status?: number;
  readonly cause?: unknown;
}> {
  get isTransient(): boolean {
    switch (this.reason) {
      case "Timeout":
      case "Transport":
        return true;
      case "Status":
        return this.status === 408 || this.status === 429 || (this.status ?? 0) >= 500;
      default:
        return false;
    }
  }
}

export interface TextResponse {
  readonly status: number;
  readonly contentType: string;
  readonly body: string;
}

export const userAgent = "Mozilla/5.0 (compatible; SeeLaterBot/1.0)";

const toError = (url: string, cause: unknown): ContentFetchError => {
  if (Cause.isTimeoutError(cause)) return new ContentFetchError({ url, reason: "Timeout", cause });
  if (cause instanceof HttpClientError.HttpClientError) {
    const reason = cause.reason;
    if (reason._tag === "StatusCodeError") {
      return new ContentFetchError({
        url,
        reason: "Status",
        status: reason.response.status,
        cause,
      });
    }
    if (reason._tag === "TransportError") {
      return new ContentFetchError({ url, reason: "Transport", cause });
    }
  }
  return new ContentFetchError({ url, reason: "Decode", cause });
};

export const getText = (
  url: string,
  headers: Readonly<Record<string, string>> = {},
): Effect.Effect<TextResponse, ContentFetchError, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const client = HttpClient.filterStatusOk(yield* HttpClient.HttpClient);
    const policy = yield* FetchPolicy;
    const attempt = client.get(url, { headers: { "user-agent": userAgent, ...headers } }).pipe(
      Effect.flatMap((response) =>
        Effect.map(response.text, (body) => ({
          status: response.status,
          contentType: (response.headers["content-type"] ?? "").toLowerCase(),
          body,
        })),
      ),
      Effect.timeout(policy.timeout),
      Effect.mapError((cause) => toError(url, cause)),
    );
    return yield* Effect.retry(attempt, {
      schedule: policy.retrySchedule,
      times: policy.retries,
      while: (error) => error.isTransient,
    });
  });

const probeTimeout = "5 seconds";

export const exists = (url: string): Effect.Effect<boolean, never, HttpClient.HttpClient> =>
  Effect.gen(function* () {
    const client = HttpClient.filterStatusOk(yield* HttpClient.HttpClient);
    return yield* client.head(url, { headers: { "user-agent": userAgent } }).pipe(
      Effect.timeout(probeTimeout),
      Effect.as(true),
      Effect.orElseSucceed(() => false),
    );
  });
