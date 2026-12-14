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

/** Close every tab with this URL on the target device. */
export const CloseTabPayload = Schema.Struct({
  kind: Schema.Literal("close-tab"),
  url: Link.Url,
}).annotate({ identifier: "CloseTabPayload" });
export type CloseTabPayload = typeof CloseTabPayload.Type;

/**
 * Open the URL in a new tab on the target device ("Open on <device>" from another device). With a
 * `space`, the tab opens in that space (its tab group, made when missing), as the popup opens a
 * saved link; without one, in the current window.
 */
export const OpenUrlPayload = Schema.Struct({
  kind: Schema.Literal("open-url"),
  url: Link.Url,
  space: Schema.optionalKey(Space.Space),
}).annotate({ identifier: "OpenUrlPayload" });
export type OpenUrlPayload = typeof OpenUrlPayload.Type;

/**
 * The payload union, discriminated by `kind`. Add a member here for each new command. A device
 * built before a member was added acks it `failed` (it decodes commands one at a time).
 */
export const CommandPayload = Schema.Union([CloseTabPayload, OpenUrlPayload]).annotate({
  identifier: "CommandPayload",
});
export type CommandPayload = typeof CommandPayload.Type;

export const CommandKind = Schema.Literals(["close-tab", "open-url"]).annotate({
  identifier: "CommandKind",
});
export type CommandKind = typeof CommandKind.Type;

/** A command queued for a device. The device picks it up and reports the outcome. */
export const Command = Schema.Struct({
  id: CommandId,
  deviceId: Device.DeviceId,
  payload: CommandPayload,
  status: CommandStatus,
  createdAt: Timestamp.Timestamp,
  completedAt: Schema.NullOr(Timestamp.Timestamp),
}).annotate({ identifier: "Command" });
export type Command = typeof Command.Type;
