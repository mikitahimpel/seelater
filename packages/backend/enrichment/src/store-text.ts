import * as Blobs from "@seelater/backend-platform/blobs";
import type * as Link from "@seelater/contracts-domain/link";
import type * as Effect from "effect/Effect";
import type * as Option from "effect/Option";

export const key = (id: Link.LinkId): string => Blobs.linkTextKey(id);

export const storeText = (
  id: Link.LinkId,
  text: string,
): Effect.Effect<void, Blobs.BlobsError, Blobs.Blobs> =>
  Blobs.Blobs.use((blobs) =>
    blobs.put(key(id), text, { contentType: "text/plain; charset=utf-8" }),
  );

export const readText = (
  id: Link.LinkId,
): Effect.Effect<Option.Option<string>, Blobs.BlobsError, Blobs.Blobs> =>
  Blobs.Blobs.use((blobs) => blobs.getText(key(id)));
