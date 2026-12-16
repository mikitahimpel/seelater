import * as Command from "@seelater/contracts-domain/command";
import type * as Device from "@seelater/contracts-domain/device";
import * as Alarms from "@seelater/ext-platform/browser-alarms";
import type * as Spaces from "@seelater/ext-platform/browser-spaces";
import type * as Storage from "@seelater/ext-platform/browser-storage";
import type * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as HttpClientResponse from "effect/http/HttpClientResponse";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Semaphore from "effect/Semaphore";
import * as Stream from "effect/Stream";
import * as DeviceMode from "./device-mode.ts";
import * as ExecuteCommand from "./execute-command.ts";

export const alarmName = "stash/device-commands";

export const periodInMinutes = 1;

export interface Executed {
  readonly id: Command.CommandId;
  readonly status: ExecuteCommand.Outcome;
}

const decodeCommand = Schema.decodeUnknownOption(Command.Command);
const decodeId = Schema.decodeUnknownOption(Schema.Struct({ id: Command.CommandId }));

const pendingCommands = Effect.fnUntraced(function* (deviceId: Device.DeviceId) {
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const response = yield* client.devices.listCommands({
    params: { id: deviceId },
    query: { status: "pending" },
    responseMode: "response-only",
  });
  const body = yield* HttpClientResponse.filterStatusOk(response).pipe(
    Effect.flatMap((ok) => ok.json),
  );
  return Array.isArray(body) ? body : [];
});

const ack = (id: Command.CommandId, status: ExecuteCommand.Outcome) =>
  Effect.flatMap(SeeLaterApiClient.SeeLaterApiClient, (client) =>
    client.devices.ackCommand({ params: { id }, payload: { status } }),
  ).pipe(
    Effect.as(Option.some<Executed>({ id, status })),
    Effect.catch((error) =>
      Effect.as(Effect.logWarning("ack failed", id, error), Option.none<Executed>()),
    ),
  );

const refuse = (id: Command.CommandId) =>
  Effect.andThen(Effect.logInfo("view only: command refused", id), ack(id, "failed"));

const run = (mode: Device.DeviceMode) => (raw: unknown) =>
  Option.match(decodeCommand(raw), {
    onSome: (command) =>
      mode === "view"
        ? refuse(command.id)
        : Effect.flatMap(ExecuteCommand.execute(command.payload), (status) =>
            ack(command.id, status),
          ),
    onNone: () =>
      Option.match(decodeId(raw), {
        onSome: ({ id }) => ack(id, "failed"),
        onNone: () => Effect.succeedNone,
      }),
  });

export const pollOnce: Effect.Effect<
  ReadonlyArray<Executed>,
  Effect.Error<typeof DeviceMode.currentDevice> | Effect.Error<ReturnType<typeof pendingCommands>>,
  SeeLaterApiClient.SeeLaterApiClient | Tabs.Tabs | Spaces.OpenInSpace | Storage.Storage
> = Effect.gen(function* () {
  const deviceId = yield* DeviceMode.currentDevice;
  const mode = yield* DeviceMode.refresh(deviceId).pipe(Effect.catch(() => DeviceMode.stored));
  const commands = yield* pendingCommands(deviceId);
  const acked = yield* Effect.forEach(commands, run(mode));
  return acked.flatMap(Option.toArray);
}).pipe(
  Effect.catchIf(
    (error) => error._tag === "ConfigError" && error.reason === "Missing",
    () => Effect.succeed([]),
  ),
);

export const layer: Layer.Layer<
  never,
  never,
  | Alarms.Alarms
  | SeeLaterApiClient.SeeLaterApiClient
  | Tabs.Tabs
  | Spaces.OpenInSpace
  | Storage.Storage
> = Layer.effectDiscard(
  Effect.gen(function* () {
    const alarms = yield* Alarms.Alarms;
    const lock = yield* Semaphore.make(1);
    const poll = pollOnce.pipe(
      Effect.ignore({ log: "Warn", message: "polling commands failed" }),
      Semaphore.withPermit(lock),
    );
    yield* alarms.fired.pipe(
      Stream.filter((alarm) => alarm.name === alarmName),
      Stream.runForEach(() => poll),
      Effect.forkScoped,
    );
    const existing = yield* alarms.list.pipe(Effect.orElseSucceed(() => []));
    if (!existing.some((alarm) => alarm.name === alarmName)) {
      yield* alarms
        .create(alarmName, { periodInMinutes })
        .pipe(Effect.ignore({ log: "Warn", message: "creating the commands alarm failed" }));
    }
    yield* Effect.forkScoped(poll);
  }),
);
