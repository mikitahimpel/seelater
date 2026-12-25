import type * as TabsGroup from "@seelater/contracts-api/tabs";
import type * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Device from "@seelater/contracts-domain/device";
import type * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as DateTime from "effect/DateTime";

export const modeOptions: ReadonlyArray<{
  readonly value: Device.DeviceMode;
  readonly label: string;
}> = [
  { value: "view", label: "View only" },
  { value: "control", label: "Control browser" },
];

export const hasMode = (kind: Device.DeviceKind): boolean => Device.isBrowserExtension(kind);

export const modeHints: Readonly<Record<Device.DeviceMode, string>> = {
  view: "Shows its tabs. SeeLater changes nothing in it.",
  control: "SeeLater may close its tabs and open saved links in their spaces.",
};

export interface DeviceRow {
  readonly device: Device.Device;
  readonly lastSeen: DateTime.Utc | null | undefined;
  readonly silentSince: DateTime.Utc | null;
}

export interface TokenRow {
  readonly token: ApiToken.ApiTokenInfo;
  readonly label: string | undefined;
}

export interface Rows {
  readonly devices: ReadonlyArray<DeviceRow>;
  readonly tokens: ReadonlyArray<TokenRow>;
}

const byActiveThenNewest = (a: ApiToken.ApiTokenInfo, b: ApiToken.ApiTokenInfo): number =>
  Number(a.revokedAt !== null) - Number(b.revokedAt !== null) ||
  DateTime.toEpochMillis(b.createdAt) - DateTime.toEpochMillis(a.createdAt);

export const withLiveModes = (
  devices: ReadonlyArray<Device.Device>,
  patches: ReadonlyMap<Device.DeviceId, LinkEvent.DeviceUpdated>,
  answeredAt: DateTime.Utc | undefined,
): ReadonlyArray<Device.Device> =>
  devices.map((device) => {
    const patch = patches.get(device.id);
    if (patch === undefined) return device;
    if (answeredAt !== undefined && !DateTime.isGreaterThan(patch.at, answeredAt)) return device;
    return patch.device;
  });

const deviceRow = (
  device: Device.Device,
  reports: ReadonlyArray<TabsGroup.DeviceTabs> | undefined,
): DeviceRow => {
  if (reports === undefined) return { device, lastSeen: undefined, silentSince: null };
  const report = reports.find((entry) => entry.device.id === device.id);
  const lastSeen = report?.lastSeenAt ?? report?.snapshot?.takenAt ?? null;
  return {
    device,
    lastSeen,
    silentSince: report?.silent === true ? lastSeen : null,
  };
};

export const make = (
  devices: ReadonlyArray<Device.Device>,
  tokens: ReadonlyArray<ApiToken.ApiTokenInfo>,
  reports: ReadonlyArray<TabsGroup.DeviceTabs> | undefined,
): Rows => {
  return {
    devices: devices.map((device) => deviceRow(device, reports)),
    tokens: tokens.toSorted(byActiveThenNewest).map((token) => ({
      token,
      label:
        token.deviceId === null
          ? (token.name ?? undefined)
          : devices.find((device) => device.id === token.deviceId)?.name,
    })),
  };
};

export const kindLabels: Readonly<Record<Device.DeviceKind, string>> = {
  zen: "Zen",
  chromium: "Chromium",
  ios: "iPhone",
  "mac-agent": "Mac agent",
};

export const shortDate = (date: DateTime.Utc): string =>
  DateTime.format(date, { locale: "en-GB", day: "numeric", month: "short" });

export const notReporting = (since: DateTime.Utc): string =>
  `Not reporting since ${shortDate(since)}`;

export const formatDate = (date: DateTime.Utc): string => DateTime.formatIsoDateUtc(date);

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;

export const formatLastSeen = (lastSeen: DateTime.Utc | null | undefined, now: DateTime.Utc) => {
  if (lastSeen === undefined) return "—";
  if (lastSeen === null) return "never";
  const ms = Math.max(0, DateTime.toEpochMillis(now) - DateTime.toEpochMillis(lastSeen));
  return ms < minute
    ? "just now"
    : ms < hour
      ? `${Math.floor(ms / minute)}m ago`
      : ms < day
        ? `${Math.floor(ms / hour)}h ago`
        : `${Math.floor(ms / day)}d ago`;
};
