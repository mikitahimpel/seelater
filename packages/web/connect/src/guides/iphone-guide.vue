<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import I18nText from "@seelater/web-i18n/i18n-text";
import { useAtomSet } from "@effect/atom-vue";
import type * as Device from "@seelater/contracts-domain/device";
import * as PageOrigin from "@seelater/web-platform/page-origin";
import { Globe, Share } from "@lucide/vue";
import Button from "@seelater/web-ui/button";
import Card from "@seelater/web-ui/card";
import Disclosure from "@seelater/web-ui/disclosure";
import ListRow from "@seelater/web-ui/list-row";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import Step from "@seelater/web-ui/step";
import StepList from "@seelater/web-ui/step-list";
import * as Exit from "effect/Exit";
import * as Redacted from "effect/Redacted";
import { computed, ref } from "vue";
import * as ConnectAtoms from "../connect-atoms.ts";
import * as ConnectValues from "../connect-values.ts";
import CopyValue from "./copy-value.vue";
import GuideWait from "./guide-wait.vue";
import SetUpStep from "./set-up-step.vue";

const i18n = useI18n();

const origin = PageOrigin.pageOrigin();
const shortcutLabel = computed(() => i18n.t("connect.iphone.mockLabel"));
const device = ref<Device.Device>();

const createToken = useAtomSet(() => ConnectAtoms.createToken, { mode: "promiseExit" });
const token = ref<string>();
const tokenPending = ref(false);
const tokenError = ref<string>();
const makeToken = async () => {
  if (device.value === undefined || tokenPending.value) return;
  tokenPending.value = true;
  tokenError.value = undefined;
  const exit = await createToken(device.value.id);
  tokenPending.value = false;
  if (Exit.isSuccess(exit)) token.value = Redacted.value(exit.value);
  else tokenError.value = i18n.t("connect.iphone.tokenFailed");
};
</script>

<template>
  <div class="flex min-w-0 flex-col gap-6" data-guide="iphone">
    <div class="flex min-w-0 flex-col gap-2" data-test="iphone-app">
      <p class="text-label">{{ i18n.t("connect.iphone.appTitle") }}</p>
      <p class="text-body text-muted-foreground">
        {{ i18n.t("connect.iphone.app") }}
      </p>
    </div>
    <div class="flex min-w-0 flex-col gap-2">
      <p class="text-label">{{ i18n.t("connect.iphone.shortcutTitle") }}</p>
      <StepList>
        <SetUpStep
          :number="1"
          :title="i18n.t('connect.iphone.deviceStep')"
          kind="ios"
          default-name="iPhone"
          :with-token="false"
          :action="i18n.t('connect.iphone.createDevice')"
          :device="device"
          @done="(created) => (device = created)"
        />
        <Step :number="2" :title="i18n.t('connect.iphone.makeStep')">
          <template v-if="device !== undefined">
            <p class="text-body text-muted-foreground">
              <I18nText message="connect.iphone.make">
                <template #shortcuts>
                  <span class="text-foreground">{{ i18n.t("connect.iphone.shortcutsApp") }}</span>
                </template>
                <template #shareSheet>
                  <span class="text-foreground">{{
                    i18n.t("connect.iphone.showInShareSheet")
                  }}</span>
                </template>
              </I18nText>
            </p>
            <Card data-test="shortcut-mock" v-bind="{ role: 'img', 'aria-label': shortcutLabel }">
              <ul>
                <ListRow as="li">
                  <template #leading><Share :size="16" aria-hidden="true" /></template>
                  <template #title>
                    <ListRowTitle>{{ i18n.t("connect.iphone.receive") }}</ListRowTitle>
                  </template>
                  <template #meta>
                    <span>{{ i18n.t("connect.iphone.receiveMeta") }}</span>
                  </template>
                </ListRow>
                <ListRow as="li">
                  <template #leading><Globe :size="16" aria-hidden="true" /></template>
                  <template #title>
                    <ListRowTitle>{{ i18n.t("connect.iphone.open") }}</ListRowTitle>
                  </template>
                  <template #meta>
                    <span>{{ i18n.t("connect.iphone.openMeta") }}</span>
                  </template>
                </ListRow>
              </ul>
            </Card>
            <p class="text-body text-muted-foreground">
              <I18nText message="connect.iphone.paste">
                <template #input>
                  <span class="text-foreground">{{ i18n.t("connect.iphone.shortcutInput") }}</span>
                </template>
              </I18nText>
            </p>
            <CopyValue
              :label="i18n.t('connect.iphone.shortcutUrl')"
              :value="ConnectValues.shortcutUrl(origin, device.id)"
            />
          </template>
          <p v-else class="text-body text-muted-foreground">
            {{ i18n.t("connect.iphone.deviceFirst") }}
          </p>
        </Step>
        <Step :number="3" :title="i18n.t('connect.iphone.shareStep')">
          <p class="text-body text-muted-foreground">
            {{ i18n.t("connect.iphone.share") }}
          </p>
          <GuideWait
            v-if="device !== undefined"
            :awaited="{ _tag: 'Device', deviceId: device.id }"
            :waiting="i18n.t('connect.iphone.waiting')"
            :contact="i18n.t('connect.iphone.contact')"
          />
        </Step>
      </StepList>
    </div>

    <Disclosure :summary="i18n.t('connect.iphone.advanced')">
      <div class="flex min-w-0 flex-col gap-2">
        <p class="text-label">{{ i18n.t("connect.iphone.tokenShortcut") }}</p>
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.iphone.tokenDetail") }}
        </p>
        <template v-if="token !== undefined">
          <CopyValue
            :label="i18n.t('connect.iphone.apiAddress')"
            :value="ConnectValues.saveLinkEndpoint(origin)"
          />
          <CopyValue
            :label="i18n.t('connect.iphone.authHeader')"
            :value="ConnectValues.bearer(token)"
          />
        </template>
        <div v-else class="flex min-w-0 flex-col gap-2">
          <div>
            <Button as-child variant="secondary" size="sm">
              <button
                type="button"
                data-action="create-token"
                :disabled="device === undefined || tokenPending"
                @click="makeToken"
              >
                {{
                  tokenPending
                    ? i18n.t("connect.setUp.creating")
                    : i18n.t("connect.iphone.createToken")
                }}
              </button>
            </Button>
          </div>
          <p v-if="device === undefined" class="text-meta text-muted-foreground">
            {{ i18n.t("connect.iphone.stepOneFirst") }}
          </p>
          <p v-if="tokenError" role="alert" class="text-meta text-destructive">{{ tokenError }}</p>
        </div>
      </div>
      <div class="flex min-w-0 flex-col gap-2">
        <p class="text-label">{{ i18n.t("connect.iphone.bookmarklet") }}</p>
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.iphone.bookmarkletDetail") }}
        </p>
        <CopyValue
          :label="i18n.t('connect.iphone.bookmarklet')"
          :value="ConnectValues.bookmarklet(origin)"
        />
      </div>
    </Disclosure>
  </div>
</template>
