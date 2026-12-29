<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { injectRegistry, useAtom, useAtomSet, useAtomValue } from "@effect/atom-vue";
import type * as Device from "@seelater/contracts-domain/device";
import ConnectSection from "@seelater/web-connect/connect-section";
import type * as ConnectStatus from "@seelater/web-connect/connect-status";
import Button from "@seelater/web-ui/button";
import ErrorState from "@seelater/web-ui/error-state";
import ListRow from "@seelater/web-ui/list-row";
import ListRowSkeleton from "@seelater/web-ui/list-row-skeleton";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SegmentedControl from "@seelater/web-ui/segmented-control";
import Skeleton from "@seelater/web-ui/skeleton";
import SectionHeader from "@seelater/web-ui/section-header";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import { computed, ref } from "vue";
import { RouterLink } from "vue-router";
import ConfirmDialog from "../members/confirm-dialog.vue";
import NewTokenDialog from "../new-token-dialog.vue";
import * as SettingsAtoms from "../settings-atoms.ts";
import * as SettingsRows from "../settings-rows.ts";

const i18n = useI18n();

defineProps<{
  guide?: ConnectStatus.Source | undefined;
}>();

const registry = injectRegistry();
const rows = useAtomValue(() => SettingsAtoms.rows);
const loading = useDelayedLoading(() => AsyncResult.isInitial(rows.value));
const revealed = useRevealed(loading);
const retry = () => SettingsAtoms.refresh(registry);
const now = DateTime.nowUnsafe();
const modeOptions = computed(() =>
  SettingsRows.modeOptions.map((option) => ({ value: option.value, label: i18n.t(option.label) })),
);
const count = computed(() =>
  AsyncResult.isSuccess(rows.value) ? { count: rows.value.value.devices.length } : {},
);
const deviceNames = computed(
  () =>
    new Map(
      AsyncResult.isSuccess(rows.value)
        ? rows.value.value.devices.map((row) => [row.device.id, row.device.name])
        : [],
    ),
);

const [issued, issue] = useAtom(() => SettingsAtoms.issueToken);
const issuing = computed(() => issued.value.waiting);
const issueError = computed(() =>
  AsyncResult.isFailure(issued.value) ? i18n.t("settings.devices.tokenFailed") : undefined,
);
const created = computed(() =>
  AsyncResult.isSuccess(issued.value) && !issued.value.waiting ? issued.value.value : undefined,
);
const newToken = (deviceId: Device.DeviceId) => issue({ _tag: "ExistingDevice", deviceId });

const changeMode = useAtomSet(() => SettingsAtoms.setMode, { mode: "promiseExit" });
const switching = ref<ReadonlyMap<Device.DeviceId, Device.DeviceMode>>(new Map());
const modeError = ref<Device.DeviceId | undefined>(undefined);
const modeOf = (device: Device.Device): Device.DeviceMode =>
  switching.value.get(device.id) ?? device.mode;
const setMode = async (device: Device.Device, mode: Device.DeviceMode) => {
  if (mode === modeOf(device)) return;
  modeError.value = undefined;
  switching.value = new Map(switching.value).set(device.id, mode);
  const exit = await changeMode({ deviceId: device.id, mode });
  const rest = new Map(switching.value);
  rest.delete(device.id);
  switching.value = rest;
  if (Exit.isFailure(exit)) modeError.value = device.id;
};

const remove = useAtomSet(() => SettingsAtoms.removeDevice, { mode: "promiseExit" });
const removing = ref<Device.Device | undefined>(undefined);
const removePending = ref(false);
const removeError = ref<string | undefined>(undefined);
const askToRemove = (device: Device.Device) => {
  removeError.value = undefined;
  removing.value = device;
};
const cancelRemove = () => {
  if (!removePending.value) removing.value = undefined;
};
const confirmRemove = async () => {
  const device = removing.value;
  if (device === undefined) return;
  removePending.value = true;
  const exit = await remove(device.id);
  removePending.value = false;
  if (Exit.isFailure(exit)) {
    removeError.value = i18n.t("settings.devices.removeFailed");
    return;
  }
  removing.value = undefined;
};

const copy = useAtomSet(() => SettingsAtoms.copyToken, { mode: "promiseExit" });
const copyState = ref<"idle" | "copied" | "failed">("idle");
const copyCreated = async () => {
  if (created.value === undefined) return;
  copyState.value = Exit.isSuccess(await copy(created.value.token)) ? "copied" : "failed";
};
const dismissCreated = () => {
  issue(Atom.Reset);
  copyState.value = "idle";
};
</script>

<template>
  <ConnectSection :guide="guide">
    <SectionHeader :title="i18n.t('settings.devices.title')" as="h3" v-bind="count" />

    <p v-if="issueError" role="alert" class="text-body text-destructive">
      {{ issueError }}
    </p>

    <ul
      v-if="loading || AsyncResult.isInitial(rows)"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton v-for="n in 2" :key="n" as="li" trailing :index="n">
        <div class="flex flex-col items-start gap-2">
          <Skeleton shape="chip" class="w-56" />
          <div>
            <Skeleton class="w-64" />
            <Skeleton class="w-40 sm:hidden" />
          </div>
        </div>
      </ListRowSkeleton>
    </ul>
    <ErrorState
      v-else-if="AsyncResult.isFailure(rows)"
      :title="i18n.t('settings.devices.loadFailed')"
      @retry="retry"
    />
    <ul v-else-if="rows.value.devices.length === 0">
      <ListRow as="li" data-test="no-devices">
        <template #title>
          <ListRowTitle muted>{{ i18n.t("settings.devices.none") }}</ListRowTitle>
        </template>
      </ListRow>
    </ul>
    <ul v-else :class="revealed && 'content-in'">
      <ListRow v-for="row in rows.value.devices" :key="row.device.id" as="li" data-test="device">
        <template #title>
          <ListRowTitle v-bind="{ 'data-test': 'device-name' }">{{ row.device.name }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{ SettingsRows.kindLabel(row.device.kind, i18n) }}</span>
          <span
            v-if="row.silentSince !== null"
            class="text-signal"
            :title="SettingsRows.formatDate(row.silentSince)"
            data-test="device-silent"
            >{{ SettingsRows.notReporting(row.silentSince, i18n) }}</span
          >
          <span v-else :title="row.lastSeen ? SettingsRows.formatDate(row.lastSeen) : undefined">
            {{ SettingsRows.formatLastSeen(row.lastSeen, now, i18n) }}
          </span>
        </template>
        <div v-if="SettingsRows.hasMode(row.device.kind)" class="flex flex-col items-start gap-2">
          <SegmentedControl
            size="sm"
            :label="i18n.t('settings.devices.modeLabel', { device: row.device.name })"
            :options="modeOptions"
            :model-value="modeOf(row.device)"
            data-test="device-mode"
            @update:model-value="(mode) => setMode(row.device, mode)"
          />
          <span
            v-if="modeError === row.device.id"
            role="alert"
            class="text-meta text-destructive"
            data-test="device-mode-error"
            >{{ i18n.t("settings.devices.modeFailed") }}</span
          >
          <span v-else class="text-meta text-muted-foreground" data-test="device-mode-hint">{{
            i18n.t(SettingsRows.modeHints[modeOf(row.device)])
          }}</span>
        </div>
        <template v-if="row.silentSince !== null" #trailing>
          <Button as-child variant="ghost" size="sm">
            <RouterLink
              :to="{ name: 'settings-devices', query: { guide: 'extension' } }"
              data-test="reconnect"
              >{{ i18n.t("settings.devices.reconnect") }}</RouterLink
            >
          </Button>
          <Button as-child variant="ghost" size="sm">
            <button type="button" data-test="remove-device" @click="askToRemove(row.device)">
              {{ i18n.t("settings.remove") }}
            </button>
          </Button>
        </template>
        <template v-else #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="new-token"
              :disabled="issuing"
              @click="newToken(row.device.id)"
            >
              {{ i18n.t("settings.devices.newToken") }}
            </button>
          </Button>
        </template>
      </ListRow>
    </ul>

    <ConfirmDialog
      :open="removing !== undefined"
      :title="
        i18n.t('settings.devices.removeTitle', {
          device: removing?.name ?? i18n.t('settings.devices.theDevice'),
        })
      "
      :description="i18n.t('settings.devices.removeDescription')"
      :action="i18n.t('settings.remove')"
      :pending-action="i18n.t('settings.removing')"
      :pending="removePending"
      :error="removeError"
      @confirm="confirmRemove"
      @cancel="cancelRemove"
    />
    <NewTokenDialog
      :token="created"
      :device-name="
        created && created.deviceId !== null ? deviceNames.get(created.deviceId) : undefined
      "
      :copy="copyState"
      @copy="copyCreated"
      @dismiss="dismissCreated"
    />
  </ConnectSection>
</template>
