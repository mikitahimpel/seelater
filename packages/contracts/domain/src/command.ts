import { Schema } from "effect";
import * as Device from "./device.ts";
import * as Link from "./link.ts";
import * as Space from "./space.ts";
import * as Timestamp from "./timestamp.ts";

export const CommandId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("CommandId"),
).annotate({ identifier: "CommandId" });
export type CommandId = typeof CommandId.Type;

export const CommandStatus = Schema.Literals(["pending", "done", "failed"]).annotate({
  identifier: "CommandStatus",
});
export type CommandStatus = typeof CommandStatus.Type;

export const CloseTabPayload = Schema.Struct({
  kind: Schema.Literal("close-tab"),
  url: Link.Url,
}).annotate({ identifier: "CloseTabPayload" });
export type CloseTabPayload = typeof CloseTabPayload.Type;

export const OpenUrlPayload = Schema.Struct({
  kind: Schema.Literal("open-url"),
  url: Link.Url,
  space: Schema.optionalKey(Space.Space),
}).annotate({ identifier: "OpenUrlPayload" });
export type OpenUrlPayload = typeof OpenUrlPayload.Type;

export const CommandPayload = Schema.Union([CloseTabPayload, OpenUrlPayload]).annotate({
  identifier: "CommandPayload",
});
export type CommandPayload = typeof CommandPayload.Type;

export const CommandKind = Schema.Literals(["close-tab", "open-url"]).annotate({
  identifier: "CommandKind",
});
export type CommandKind = typeof CommandKind.Type;

export const Command = Schema.Struct({
  id: CommandId,
  deviceId: Device.DeviceId,
  payload: CommandPayload,
  status: CommandStatus,
  createdAt: Timestamp.Timestamp,
  completedAt: Schema.NullOr(Timestamp.Timestamp),
}).annotate({ identifier: "Command" });
export type Command = typeof Command.Type;
