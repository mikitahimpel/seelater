import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

export interface ShareData {
  readonly title?: string;
  readonly text?: string;
  readonly url?: string;
}

export type ShareErrorReason = "Unsupported" | "Aborted" | "NotAllowed" | "Failed";

export class ShareError extends Data.TaggedError("ShareError")<{
  readonly reason: ShareErrorReason;
  readonly cause?: unknown;
}> {}

export class Share extends Context.Service<
  Share,
  {
    readonly canShare: (data: ShareData) => Effect.Effect<boolean>;
    readonly share: (data: ShareData) => Effect.Effect<void, ShareError>;
  }
>()("@seelater/web-platform/Share") {}

const reasonOf = (cause: unknown): ShareErrorReason => {
  if (cause instanceof DOMException) {
    if (cause.name === "AbortError") return "Aborted";
    if (cause.name === "NotAllowedError") return "NotAllowed";
    if (cause.name === "DataError") return "Unsupported";
  }
  return "Failed";
};

const canShareSync = (data: ShareData): boolean =>
  typeof navigator.share === "function" &&
  (typeof navigator.canShare !== "function" || navigator.canShare(data));

export const layer: Layer.Layer<Share> = Layer.succeed(Share)({
  canShare: (data) => Effect.sync(() => canShareSync(data)),
  share: (data) =>
    Effect.suspend(() =>
      canShareSync(data)
        ? Effect.tryPromise({
            try: () => navigator.share(data),
            catch: (cause) => new ShareError({ reason: reasonOf(cause), cause }),
          })
        : Effect.fail(new ShareError({ reason: "Unsupported" })),
    ),
});
