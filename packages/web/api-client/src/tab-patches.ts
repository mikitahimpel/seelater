import type * as TabsGroup from "@seelater/contracts-api/tabs";
import type * as Device from "@seelater/contracts-domain/device";
import type * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as DateTime from "effect/DateTime";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";

export type Patches = ReadonlyMap<Device.DeviceId, LinkEvent.TabsUpdated>;

export const state: Atom.Writable<Patches> = Atom.make<Patches>(new Map()).pipe(Atom.keepAlive);

export type DevicePatches = ReadonlyMap<Device.DeviceId, LinkEvent.DeviceUpdated>;

export const devices: Atom.Writable<DevicePatches> = Atom.make<DevicePatches>(new Map()).pipe(
  Atom.keepAlive,
);

export const gaps: Atom.Writable<number> = Atom.make(0).pipe(Atom.keepAlive);

const takenAt = (snapshot: { readonly takenAt: DateTime.Utc } | null | undefined): number =>
  snapshot === null || snapshot === undefined
    ? -Infinity
    : DateTime.toEpochMillis(snapshot.takenAt);

export const record = (registry: AtomRegistry.AtomRegistry, event: LinkEvent.TabsUpdated): void => {
  const known = registry.get(state).get(event.device.id);
  if (known !== undefined && takenAt(known.snapshot) >= takenAt(event.snapshot)) return;
  registry.update(state, (patches) => new Map(patches).set(event.device.id, event));
};

export const recordDevice = (
  registry: AtomRegistry.AtomRegistry,
  event: LinkEvent.DeviceUpdated,
): void => {
  const known = registry.get(devices).get(event.device.id);
  if (known !== undefined && DateTime.toEpochMillis(known.at) >= DateTime.toEpochMillis(event.at)) {
    return;
  }
  registry.update(devices, (patches) => new Map(patches).set(event.device.id, event));
};

export const markGap = (registry: AtomRegistry.AtomRegistry): void =>
  registry.update(gaps, (count) => count + 1);

const isAfter = (patch: { readonly at: DateTime.Utc }, all: TabsGroup.AllTabs): boolean =>
  all.at === undefined || DateTime.toEpochMillis(patch.at) > DateTime.toEpochMillis(all.at);

const withDevice = (
  entry: TabsGroup.DeviceTabs,
  setAt: DateTime.Utc | undefined,
  all: TabsGroup.AllTabs,
  devicePatches: DevicePatches,
): TabsGroup.DeviceTabs => {
  const patch = devicePatches.get(entry.device.id);
  if (patch === undefined || !isAfter(patch, all)) return entry;
  if (setAt !== undefined && DateTime.toEpochMillis(setAt) >= DateTime.toEpochMillis(patch.at)) {
    return entry;
  }
  return { ...entry, device: patch.device };
};

const fromPatch = (patch: LinkEvent.TabsUpdated): TabsGroup.DeviceTabs => ({
  device: patch.device,
  snapshot: patch.snapshot,
  saved: patch.saved,
  lastSeenAt: patch.at,
  silent: false,
});

export const apply = (
  all: TabsGroup.AllTabs,
  patches: Patches,
  devicePatches: DevicePatches = new Map(),
): TabsGroup.AllTabs => {
  if (patches.size === 0 && devicePatches.size === 0) return all;
  let changed = false;
  const listed = new Set<string>();
  const laid = (entry: TabsGroup.DeviceTabs, setAt: DateTime.Utc | undefined) => {
    const next = withDevice(entry, setAt, all, devicePatches);
    if (next !== entry) changed = true;
    return next;
  };
  const entries = all.devices.map((entry) => {
    listed.add(entry.device.id);
    const patch = patches.get(entry.device.id);
    if (patch === undefined || takenAt(patch.snapshot) <= takenAt(entry.snapshot)) {
      return laid(entry, undefined);
    }
    changed = true;
    return laid(fromPatch(patch), patch.at);
  });
  for (const patch of patches.values()) {
    if (listed.has(patch.device.id) || !isAfter(patch, all)) continue;
    changed = true;
    entries.push(laid(fromPatch(patch), patch.at));
  }
  return changed ? { ...all, devices: entries } : all;
};
