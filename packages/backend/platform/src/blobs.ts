import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";

export interface Blob {
  readonly bytes: Uint8Array;
  readonly contentType: Option.Option<string>;
}

export interface PutOptions {
  readonly contentType?: string;
}

export class BlobsError extends Data.TaggedError("BlobsError")<{
  readonly operation: "put" | "get" | "delete";
  readonly key: string;
  readonly cause: unknown;
}> {}

export interface R2Binding {
  put(
    key: string,
    value: string | Uint8Array,
    options?: { httpMetadata?: { contentType?: string } },
  ): Promise<unknown>;
  get(key: string): Promise<{
    arrayBuffer(): Promise<ArrayBuffer>;
    httpMetadata?: { contentType?: string };
  } | null>;
  delete(key: string | Array<string>): Promise<void>;
}

export const maxDeleteKeys = 1000;

export const linkTextKey = (linkId: string): string => `links/${linkId}.txt`;

export class Blobs extends Context.Service<
  Blobs,
  {
    readonly put: (
      key: string,
      body: string | Uint8Array,
      options?: PutOptions,
    ) => Effect.Effect<void, BlobsError>;
    readonly get: (key: string) => Effect.Effect<Option.Option<Blob>, BlobsError>;
    readonly getText: (key: string) => Effect.Effect<Option.Option<string>, BlobsError>;
    readonly delete: (key: string) => Effect.Effect<void, BlobsError>;
    readonly deleteMany: (keys: ReadonlyArray<string>) => Effect.Effect<void, BlobsError>;
  }
>()("@seelater/backend-platform/Blobs") {}

export const withText = (blobs: Omit<Blobs["Service"], "getText">): Blobs["Service"] => {
  const decoder = new TextDecoder();
  return {
    ...blobs,
    getText: (key) =>
      Effect.map(
        blobs.get(key),
        Option.map((blob) => decoder.decode(blob.bytes)),
      ),
  };
};

export const make = (bucket: R2Binding): Blobs["Service"] => {
  const call = <A>(operation: BlobsError["operation"], key: string, f: () => Promise<A>) =>
    Effect.tryPromise({ try: f, catch: (cause) => new BlobsError({ operation, key, cause }) });
  return withText({
    put: (key, body, options = {}) =>
      call("put", key, () =>
        bucket.put(
          key,
          body,
          options.contentType === undefined
            ? {}
            : { httpMetadata: { contentType: options.contentType } },
        ),
      ).pipe(Effect.asVoid),
    get: (key) =>
      call("get", key, async () => {
        const object = await bucket.get(key);
        if (object === null) return Option.none();
        return Option.some({
          bytes: new Uint8Array(await object.arrayBuffer()),
          contentType: Option.fromNullishOr(object.httpMetadata?.contentType),
        });
      }),
    delete: (key) => call("delete", key, () => bucket.delete(key)),
    deleteMany: (keys) =>
      keys.length === 0
        ? Effect.void
        : call("delete", `${keys.length} keys`, () => bucket.delete([...keys])),
  });
};

export const layer = (bucket: R2Binding): Layer.Layer<Blobs> => Layer.succeed(Blobs)(make(bucket));
