import * as StashConfig from "@stash/backend-platform/stash-config";
import * as Effect from "effect/Effect";

export interface RelyingParty {
  readonly id: string;
  readonly origin: string;
  readonly name: string;
}

export const name = "Stash";

export const relyingParty: Effect.Effect<RelyingParty, never, StashConfig.StashConfig> = Effect.map(
  Effect.service(StashConfig.StashConfig),
  (config) => {
    const origin = new URL(config.webOrigin);
    return { id: origin.hostname, origin: origin.origin, name };
  },
);
