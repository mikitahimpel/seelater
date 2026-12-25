import * as Device from "@seelater/contracts-domain/device";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

export class BrowserIdentity extends Context.Service<
  BrowserIdentity,
  { readonly current: Effect.Effect<Device.ExtensionBrowser> }
>()("@seelater/ext-platform/BrowserIdentity") {}

export interface Signals {
  readonly userAgent: string;
  readonly brave: boolean;
}

export const detect = (signals: Signals): Device.ExtensionBrowser => {
  if (signals.brave) return "brave";
  if (/\bEdg\//.test(signals.userAgent)) return "edge";
  if (/\bChrome\//.test(signals.userAgent)) return "chrome";
  return "zen";
};

const isBrave = (): Promise<boolean> => {
  const brave = (navigator as { readonly brave?: { readonly isBrave?: () => Promise<boolean> } })
    .brave;
  return brave?.isBrave === undefined ? Promise.resolve(false) : brave.isBrave();
};

export const layer: Layer.Layer<BrowserIdentity> = Layer.succeed(BrowserIdentity)({
  current: Effect.promise(isBrave).pipe(
    Effect.map((brave) => detect({ userAgent: navigator.userAgent, brave })),
    Effect.orElseSucceed(() => detect({ userAgent: navigator.userAgent, brave: false })),
  ),
});
