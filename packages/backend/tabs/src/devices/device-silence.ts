import * as Device from "@seelater/contracts-domain/device";
import * as DateTime from "effect/DateTime";
import * as Duration from "effect/Duration";

export const extensionHeartbeat = Duration.minutes(5);

export const silentAfter = Duration.times(extensionHeartbeat, 3);

export const isSilent = (input: {
  readonly kind: Device.DeviceKind;
  readonly tabsTakenAt: DateTime.Utc | null;
  readonly lastSeenAt: DateTime.Utc | null;
  readonly now: DateTime.Utc;
}): boolean => {
  if (!Device.isBrowserExtension(input.kind) || input.tabsTakenAt === null) return false;
  const lastSeenAt = input.lastSeenAt ?? input.tabsTakenAt;
  const silentSince = DateTime.addDuration(lastSeenAt, silentAfter);
  return DateTime.isGreaterThan(input.now, silentSince);
};
