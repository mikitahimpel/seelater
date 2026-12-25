import * as Clipboard from "@effect/platform-browser/Clipboard";
import type * as Device from "@seelater/contracts-domain/device";
import type * as Pairing from "@seelater/contracts-domain/pairing";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as Dismissals from "@seelater/web-platform/dismissals";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Effect from "effect/Effect";
import * as HttpClient from "effect/http/HttpClient";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import type * as Layer from "effect/Layer";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Reactivity from "effect/reactivity/Reactivity";
import type * as ConnectStatus from "./connect-status.ts";

export const devices = ApiAtoms.query(["devices"], (client) => client.devices.list());

export const activity = ApiAtoms.query(["devices", "links", "tabs"], (client) =>
  client.devices.activity(),
);

export const tokens = ApiAtoms.query(["tokens"], (client) => client.tokens.list());

export const info = ApiAtoms.query([], (client) => client.connect.info());

export const snapshot = Atom.make((get) =>
  AsyncResult.map(
    AsyncResult.all([get(devices), get(activity), get(tokens)]),
    ([devices, activity, tokens]): ConnectStatus.Snapshot => ({ devices, activity, tokens }),
  ),
);

export const refresh = (registry: AtomRegistry.AtomRegistry): void => {
  registry.refresh(devices);
  registry.refresh(activity);
  registry.refresh(tokens);
};

export const pollMillis = 3000;

export interface SetUp {
  readonly kind: Device.DeviceKind;
  readonly name: string;
  readonly withToken: boolean;
}

export const setUp = ApiAtoms.mutation(["devices", "tokens"], (client, input: SetUp) =>
  Effect.gen(function* () {
    const device = yield* client.devices.register({
      payload: { name: input.name, kind: input.kind },
    });
    const token = input.withToken
      ? (yield* client.tokens.create({ payload: { deviceId: device.id } })).token
      : undefined;
    return { device, token };
  }),
);

export const createToken = ApiAtoms.mutation(["tokens"], (client, deviceId: Device.DeviceId) =>
  Effect.map(client.tokens.create({ payload: { deviceId } }), (created) => created.token),
);

export const approveExtension = ApiAtoms.mutation(
  ["devices", "tokens"],
  (
    client,
    input: {
      readonly code: Pairing.PairingCode;
      readonly name: string;
      readonly kind?: Device.ExtensionKind;
    },
  ) =>
    client.pairings.approve({
      payload:
        input.kind === undefined
          ? { code: input.code, name: input.name }
          : { code: input.code, name: input.name, kind: input.kind },
    }),
);

export const clipboard: Atom.Writable<Layer.Layer<Clipboard.Clipboard>> = Atom.make(
  WebPlatform.layerClipboard,
).pipe(Atom.keepAlive);

const clipboardRuntime = Atom.runtime((get) => get(clipboard));

export const copy = clipboardRuntime.fn((text: string) =>
  Effect.flatMap(Clipboard.Clipboard, (clipboard) => clipboard.writeString(text)),
);

export const downloads: Atom.Writable<Layer.Layer<HttpClient.HttpClient>> = Atom.make(
  WebPlatform.layerHttpClient,
).pipe(Atom.keepAlive);

const downloadsRuntime = Atom.runtime((get) => get(downloads));

export const extensionInfoPath = "/downloads/stash-extension.json";

const ExtensionInfo = Schema.Struct({ signed: Schema.Boolean });

export const extensionSigned = downloadsRuntime.atom(
  Effect.gen(function* () {
    const response = yield* HttpClient.get(extensionInfoPath);
    if (response.status !== 200) return false;
    const info = Schema.decodeUnknownOption(ExtensionInfo)(yield* response.json);
    return Option.exists(info, (it) => it.signed);
  }).pipe(Effect.catch(() => Effect.succeed(false))),
);

export const dismissalsLayer: Atom.Writable<Layer.Layer<Dismissals.Dismissals>> = Atom.make(
  WebPlatform.layerDismissals,
).pipe(Atom.keepAlive);

const dismissalsRuntime = Atom.runtime((get) => get(dismissalsLayer));
const dismissalKeys = ["dismissals"];

export const claudeCardName = "claude-card";

export const claudeCardDismissed = dismissalsRuntime.factory.withReactivity(dismissalKeys)(
  dismissalsRuntime.atom(
    Dismissals.Dismissals.use((dismissals) => dismissals.isDismissed(claudeCardName)),
  ),
);

export const dismissClaudeCard = dismissalsRuntime.fn<void>()(() =>
  Dismissals.Dismissals.use((dismissals) => dismissals.dismiss(claudeCardName)).pipe(
    Reactivity.mutation(dismissalKeys),
  ),
);
