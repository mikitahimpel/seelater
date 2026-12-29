import type * as TabsGroup from "@seelater/contracts-api/tabs";
import type * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Device from "@seelater/contracts-domain/device";
import type * as LinkEvent from "@seelater/contracts-domain/link-event";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import * as DateTime from "effect/DateTime";

export const modeOptions: ReadonlyArray<{
  readonly value: Device.DeviceMode;
  readonly label: Catalogs.MessageKey;
}> = [
  { value: "view", label: "settings.devices.mode.view" },
  { value: "control", label: "settings.devices.mode.control" },
];

export const hasMode = (kind: Device.DeviceKind): boolean => Device.isBrowserExtension(kind);

export const modeHints: Readonly<Record<Device.DeviceMode, Catalogs.MessageKey>> = {
  view: "settings.devices.hint.view",
  control: "settings.devices.hint.control",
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

// Product names stay as they are; only the Mac agent is described in words.
export const kindLabel = (kind: Device.DeviceKind, translator: Translator.Translator): string => {
  switch (kind) {
    case "zen":
      return "Zen";
    case "chromium":
      return "Chromium";
    case "ios":
      return "iPhone";
    case "mac-agent":
      return translator.t("settings.devices.kind.macAgent");
  }
};

// English dates here read day first ("9 Jun", docs/design.md); other languages use their own.
const dateLocale = (language: string): string => (language === "en" ? "en-GB" : language);

export const shortDate = (date: DateTime.Utc, translator: Translator.Translator): string =>
  DateTime.format(date, {
    locale: dateLocale(translator.language),
    day: "numeric",
    month: "short",
  });

export const notReporting = (since: DateTime.Utc, translator: Translator.Translator): string =>
  translator.t("settings.devices.notReporting", { date: shortDate(since, translator) });

export const formatDate = (date: DateTime.Utc): string => DateTime.formatIsoDateUtc(date);

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;

export const formatLastSeen = (
  lastSeen: DateTime.Utc | null | undefined,
  now: DateTime.Utc,
  translator: Translator.Translator,
) => {
  if (lastSeen === undefined) return "—";
  if (lastSeen === null) return translator.t("settings.devices.lastSeen.never");
  const ms = Math.max(0, DateTime.toEpochMillis(now) - DateTime.toEpochMillis(lastSeen));
  return ms < minute
    ? translator.t("settings.devices.lastSeen.now")
    : ms < hour
      ? translator.t("settings.devices.lastSeen.minutes", { count: Math.floor(ms / minute) })
      : ms < day
        ? translator.t("settings.devices.lastSeen.hours", { count: Math.floor(ms / hour) })
        : translator.t("settings.devices.lastSeen.days", { count: Math.floor(ms / day) });
};
