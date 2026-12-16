import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";

export interface Workspace {
  readonly id: string;
  readonly name: string;
}

export class Workspaces extends Context.Service<
  Workspaces,
  {
    readonly current: Effect.Effect<Option.Option<Workspace>>;
    readonly tabIds: (workspace: Workspace) => Effect.Effect<ReadonlyArray<number>>;
  }
>()("@seelater/ext-platform/Workspaces") {}

export const layer: Layer.Layer<Workspaces> = Layer.succeed(Workspaces)({
  current: Effect.succeedNone,
  tabIds: () => Effect.succeed([]),
});
