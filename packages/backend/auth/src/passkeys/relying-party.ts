import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as Effect from "effect/Effect";

export interface RelyingParty {
  readonly id: string;
  readonly origin: string;
  readonly name: string;
}

export const name = "SeeLater";

export const relyingParty: Effect.Effect<RelyingParty, never, SeeLaterConfig.SeeLaterConfig> =
  Effect.map(Effect.service(SeeLaterConfig.SeeLaterConfig), (config) => {
    const origin = new URL(config.webOrigin);
    return { id: origin.hostname, origin: origin.origin, name };
  });
