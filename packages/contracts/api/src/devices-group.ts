import * as Command from "@seelater/contracts-domain/command";
import * as Device from "@seelater/contracts-domain/device";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const RegisterDevice = Schema.Struct({
  name: Device.DeviceName,
  kind: Device.DeviceKind,
}).annotate({ identifier: "RegisterDevice" });
export type RegisterDevice = typeof RegisterDevice.Type;

export const UpdateDevice = Schema.Struct({
  mode: Device.DeviceMode,
}).annotate({ identifier: "UpdateDevice" });
export type UpdateDevice = typeof UpdateDevice.Type;

export const ListCommandsQuery = Schema.Struct({
  status: Schema.optionalKey(Command.CommandStatus),
}).annotate({ identifier: "ListCommandsQuery" });
export type ListCommandsQuery = typeof ListCommandsQuery.Type;

export const AckCommand = Schema.Struct({
  status: Schema.Literals(["done", "failed"]),
}).annotate({ identifier: "AckCommand" });
export type AckCommand = typeof AckCommand.Type;

const DeviceIdParams = { id: Device.DeviceId };

export class DevicesGroup extends HttpApiGroup.make("devices")
  .add(
    HttpApiEndpoint.get("list", "/devices", {
      success: Schema.Array(Device.Device),
    }),
    HttpApiEndpoint.get("activity", "/devices/activity", {
      success: Schema.Array(Device.DeviceActivity),
    }),
    HttpApiEndpoint.post("register", "/devices", {
      payload: RegisterDevice,
      success: Device.Device.pipe(HttpApiSchema.status(201)),
    }),
    HttpApiEndpoint.patch("update", "/devices/:id", {
      params: DeviceIdParams,
      payload: UpdateDevice,
      success: Device.Device,
      error: [ErrorStatuses.NotFound, ErrorStatuses.Forbidden],
    }),
    HttpApiEndpoint.delete("remove", "/devices/:id", {
      params: DeviceIdParams,
      success: HttpApiSchema.NoContent,
      error: [ErrorStatuses.NotFound, ErrorStatuses.Forbidden],
    }),
    HttpApiEndpoint.post("sendCommand", "/devices/:id/commands", {
      params: DeviceIdParams,
      payload: Command.CommandPayload,
      success: Command.Command.pipe(HttpApiSchema.status(201)),
      error: [ErrorStatuses.NotFound, ErrorStatuses.Conflict],
    }),
    HttpApiEndpoint.get("listCommands", "/devices/:id/commands", {
      params: DeviceIdParams,
      query: ListCommandsQuery,
      success: Schema.Array(Command.Command),
      error: [ErrorStatuses.NotFound, ErrorStatuses.Forbidden],
    }),
    HttpApiEndpoint.post("ackCommand", "/commands/:id/ack", {
      params: { id: Command.CommandId },
      payload: AckCommand,
      success: Command.Command,
      error: [ErrorStatuses.NotFound, ErrorStatuses.Forbidden, ErrorStatuses.Conflict],
    }),
  )
  .middleware(Security.Authorization) {}
