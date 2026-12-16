import type * as Live from "@seelater/ext-platform/live";
import * as Effect from "effect/Effect";
import type * as ManagedRuntime from "effect/ManagedRuntime";
import * as Option from "effect/Option";
import * as SaveAllAndClose from "./save-all-and-close.ts";

export type Actions = {
  readonly load: () => Promise<SaveAllAndClose.Plan | null>;
  readonly confirm: () => Promise<SaveAllAndClose.Outcome | null>;
  readonly close: () => Promise<void>;
};

export const make = (runtime: ManagedRuntime.ManagedRuntime<Live.Services, never>): Actions => ({
  load: () =>
    runtime.runPromise(
      SaveAllAndClose.pending.pipe(
        Effect.map(Option.getOrNull),
        Effect.orElseSucceed(() => null),
      ),
    ),
  confirm: () =>
    runtime.runPromise(
      SaveAllAndClose.confirm.pipe(
        Effect.map(Option.getOrNull),
        Effect.orElseSucceed(() => null),
      ),
    ),
  close: () => runtime.runPromise(SaveAllAndClose.dismiss.pipe(Effect.ignore)),
});
