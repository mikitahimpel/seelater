<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import I18nText from "@seelater/web-i18n/i18n-text";
import type * as Device from "@seelater/contracts-domain/device";
import * as PageOrigin from "@seelater/web-platform/page-origin";
import Disclosure from "@seelater/web-ui/disclosure";
import Step from "@seelater/web-ui/step";
import StepList from "@seelater/web-ui/step-list";
import * as Redacted from "effect/Redacted";
import { ref } from "vue";
import * as ConnectValues from "../connect-values.ts";
import CopyValue from "./copy-value.vue";
import GuideWait from "./guide-wait.vue";
import SetUpStep from "./set-up-step.vue";

const i18n = useI18n();

const origin = PageOrigin.pageOrigin();
const device = ref<Device.Device>();
const token = ref<string>();
const done = (created: Device.Device, createdToken: Redacted.Redacted<string> | undefined) => {
  device.value = created;
  token.value = createdToken === undefined ? undefined : Redacted.value(createdToken);
};
</script>

<template>
  <div class="flex min-w-0 flex-col gap-6" data-guide="mac">
    <StepList>
      <SetUpStep
        :number="1"
        :title="i18n.t('connect.mac.tokenStep')"
        kind="mac-agent"
        default-name="Mac"
        :with-token="true"
        :action="i18n.t('connect.mac.createToken')"
        :device="device"
        @done="done"
      />
      <Step :number="2" :title="i18n.t('connect.mac.installStep')">
        <p class="text-body text-muted-foreground">
          <I18nText message="connect.mac.needs">
            <template #command>
              <span class="text-foreground" translate="no">brew install node</span>
            </template>
          </I18nText>
        </p>
        <template v-if="token !== undefined">
          <CopyValue
            :label="i18n.t('connect.mac.installCommand')"
            :value="ConnectValues.macInstallCommand(origin, token)"
          />
          <Disclosure :summary="i18n.t('connect.mac.keepOut')">
            <p class="text-body text-muted-foreground">
              {{ i18n.t("connect.mac.prompt") }}
            </p>
            <CopyValue
              :label="i18n.t('connect.mac.installNoToken')"
              :value="ConnectValues.macInstallCommandPrompt(origin)"
            />
            <CopyValue :label="i18n.t('connect.mac.deviceToken')" :value="token" />
          </Disclosure>
        </template>
        <p v-else class="text-meta text-muted-foreground">{{ i18n.t("connect.mac.tokenFirst") }}</p>
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.mac.fullDisk") }}
        </p>
      </Step>
      <Step :number="3" :title="i18n.t('connect.mac.waitStep')">
        <GuideWait
          v-if="device !== undefined"
          :awaited="{ _tag: 'Device', deviceId: device.id }"
          :waiting="i18n.t('connect.mac.waiting')"
          :contact="i18n.t('connect.mac.contact')"
        />
        <p v-else class="text-body text-muted-foreground">
          {{ i18n.t("connect.mac.reports") }}
        </p>
      </Step>
    </StepList>
    <div class="flex min-w-0 flex-col gap-2">
      <p class="text-label">{{ i18n.t("connect.mac.uninstall") }}</p>
      <CopyValue
        :label="i18n.t('connect.mac.uninstallCommand')"
        :value="ConnectValues.macUninstallCommand(origin)"
      />
    </div>
  </div>
</template>
