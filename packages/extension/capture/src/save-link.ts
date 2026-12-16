import type * as Link from "@seelater/contracts-domain/link";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";

export const offlineRetrySeconds = 60;

export const minRetrySeconds = 30;

export type Result =
  | { readonly _tag: "Saved"; readonly link: Link.Link }
  | {
      readonly _tag: "Retry";
      readonly reason: "RateLimited" | "Offline";
      readonly afterSeconds: number;
    }
  | { readonly _tag: "NeedsSetup" }
  | { readonly _tag: "Rejected" };

type Links = SeeLaterApiClient.SeeLaterApiClient["Service"]["links"];

export type SaveError =
  | Effect.Error<ReturnType<Links["save"]>>
  | Effect.Error<ReturnType<Links["saveBatch"]>>;

export const classify = (error: SaveError): Exclude<Result, { readonly _tag: "Saved" }> => {
  switch (error._tag) {
    case "RateLimited":
      return {
        _tag: "Retry",
        reason: "RateLimited",
        afterSeconds: Math.max(error.retryAfterSeconds, minRetrySeconds),
      };
    case "ConfigError":
    case "Unauthorized":
      return { _tag: "NeedsSetup" };
    case "HttpClientError": {
      const reason = error.reason;
      const status = "response" in reason ? reason.response.status : null;
      const transient =
        reason._tag === "TransportError" || (status !== null && (status >= 500 || status === 408));
      return transient
        ? { _tag: "Retry", reason: "Offline", afterSeconds: offlineRetrySeconds }
        : { _tag: "Rejected" };
    }
    default:
      return { _tag: "Rejected" };
  }
};

export const save = (
  input: Link.SaveLinkInput,
): Effect.Effect<Result, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.flatMap(SeeLaterApiClient.SeeLaterApiClient, (client) =>
    client.links.save({ payload: input }).pipe(
      Effect.map((link): Result => ({ _tag: "Saved", link })),
      Effect.catch((error) =>
        Effect.as(Effect.logWarning("capture: POST /links failed", error._tag), classify(error)),
      ),
    ),
  );
