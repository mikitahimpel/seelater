import * as WebPlatform from "@seelater/web-platform/live";
import * as Network from "@seelater/web-platform/network";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as Atom from "effect/reactivity/Atom";
import * as Stream from "effect/Stream";

export const layer: Atom.Writable<Layer.Layer<Network.Network>> = Atom.make(
  WebPlatform.layerNetwork,
).pipe(Atom.keepAlive);

const runtime = Atom.runtime((get) => get(layer));

export const online = runtime.atom(
  Stream.unwrap(Network.Network.use((network) => Effect.succeed(network.changes))),
);
