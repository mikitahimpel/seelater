<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { useAtomSet } from "@effect/atom-vue";
import { TriangleAlert } from "@lucide/vue";
import * as Device from "@seelater/contracts-domain/device";
import * as Pairing from "@seelater/contracts-domain/pairing";
import Button from "@seelater/web-ui/button";
import DeviceCode from "@seelater/web-ui/device-code";
import EmptyState from "@seelater/web-ui/empty-state";
import Input from "@seelater/web-ui/input";
import PageHeader from "@seelater/web-ui/page-header";
import Step from "@seelater/web-ui/step";
import StepList from "@seelater/web-ui/step-list";
import * as Exit from "effect/Exit";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import { computed, ref } from "vue";
import { RouterLink } from "vue-router";
import * as ConnectAtoms from "../connect-atoms.ts";
import * as PairingCheck from "./pairing-check.ts";
import GuideWait from "../guides/guide-wait.vue";

const i18n = useI18n();

const props = defineProps<{ code: string | undefined; browser?: string | undefined }>();

const code = computed(() =>
  Schema.is(Pairing.PairingCode)(props.code) ? (props.code as Pairing.PairingCode) : undefined,
);
const browser = computed<Device.ExtensionBrowser>(() =>
  Schema.is(Device.ExtensionBrowser)(props.browser) ? props.browser : "zen",
);
const browserName = computed(() => Device.browserNames[browser.value]);
const name = ref(Device.browserNames[browser.value]);
const trimmed = computed(() => name.value.trim());
const valid = computed(() => trimmed.value.length > 0 && trimmed.value.length <= 100);
const pending = ref(false);
const error = ref<string>();
const device = ref<Device.Device>();
const approve = useAtomSet(() => ConnectAtoms.approveExtension, { mode: "promiseExit" });

const submit = async () => {
  if (code.value === undefined || !valid.value || pending.value) return;
  pending.value = true;
  error.value = undefined;
  const exit = await approve({
    code: code.value,
    name: trimmed.value,
    kind: Device.kindOfBrowser(browser.value),
  });
  pending.value = false;
  if (Exit.isSuccess(exit)) {
    device.value = exit.value;
    return;
  }
  error.value = i18n.t(
    Option.exists(Exit.findErrorOption(exit), (e) => e._tag === "Conflict")
      ? "connect.pair.conflict"
      : "connect.pair.failed",
  );
};
</script>

<template>
  <div class="flex flex-col gap-6">
    <PageHeader
      :title="i18n.t('connect.pair.title', { browser: browserName })"
      :subtitle="i18n.t('connect.pair.subtitle')"
    />
    <div v-if="code === undefined" role="alert">
      <EmptyState
        :title="i18n.t('connect.pair.noCode')"
        :description="i18n.t('connect.pair.noCodeDetail')"
      >
        <template #icon><TriangleAlert aria-hidden="true" /></template>
        <template #action>
          <Button as-child>
            <RouterLink :to="{ name: 'settings-devices', query: { guide: 'extension' } }">
              {{ i18n.t("connect.pair.zenGuide") }}
            </RouterLink>
          </Button>
        </template>
      </EmptyState>
    </div>
    <StepList v-else>
      <Step :number="1" :title="i18n.t('connect.pair.checkStep')">
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.pair.check") }}
        </p>
        <div class="flex sm:max-w-sm">
          <DeviceCode :label="i18n.t('connect.pair.checkCode')" data-test="check-code">{{
            PairingCheck.checkValue(code)
          }}</DeviceCode>
        </div>
      </Step>
      <Step :number="2" :title="i18n.t('connect.pair.nameStep')" :done="device !== undefined">
        <p v-if="device !== undefined" data-test="approved" class="text-body text-muted-foreground">
          {{ i18n.t("connect.pair.approved", { name: device.name }) }}
        </p>
        <form v-else class="flex min-w-0 items-center gap-2" @submit.prevent="submit">
          <Input
            :model-value="name"
            size="sm"
            class="min-w-0 flex-1 sm:max-w-sm"
            v-bind="{
              name: 'name',
              maxlength: 100,
              'aria-label': i18n.t('connect.setUp.deviceName'),
            }"
            @update:model-value="(value) => (name = String(value ?? ''))"
          />
          <Button as-child variant="primary" size="sm">
            <button type="submit" data-action="approve" :disabled="!valid || pending">
              {{ i18n.t(pending ? "connect.pair.approving" : "connect.pair.approve") }}
            </button>
          </Button>
        </form>
        <p v-if="error" role="alert" class="text-meta text-destructive">{{ error }}</p>
      </Step>
      <Step :number="3" :title="i18n.t('connect.pair.signInStep')">
        <GuideWait
          v-if="device !== undefined"
          :awaited="{ _tag: 'Device', deviceId: device.id }"
          :waiting="i18n.t('connect.pair.waiting')"
          :contact="i18n.t('connect.pair.contact')"
        />
        <p v-else class="text-body text-muted-foreground">
          {{ i18n.t("connect.pair.checks") }}
        </p>
      </Step>
    </StepList>
  </div>
</template>
