<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import I18nText from "@seelater/web-i18n/i18n-text";
import { useAtomValue } from "@effect/atom-vue";
import { Download } from "@lucide/vue";
import * as PageOrigin from "@seelater/web-platform/page-origin";
import Button from "@seelater/web-ui/button";
import Step from "@seelater/web-ui/step";
import StepList from "@seelater/web-ui/step-list";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import * as ConnectAtoms from "../connect-atoms.ts";
import * as ConnectValues from "../connect-values.ts";
import CopyValue from "./copy-value.vue";

const i18n = useI18n();

const origin = PageOrigin.pageOrigin();
const info = useAtomValue(() => ConnectAtoms.extensionSigned);
const signed = computed(() => AsyncResult.isSuccess(info.value) && info.value.value);
const debugging = "about:debugging#/runtime/this-firefox";
</script>

<template>
  <div
    class="flex min-w-0 flex-col gap-6"
    data-guide="extension"
    :data-signed="AsyncResult.isSuccess(info) ? String(signed) : undefined"
  >
    <StepList>
      <Step :number="1" :title="i18n.t('connect.extension.downloadStep')">
        <div>
          <Button as-child variant="primary" size="sm">
            <a :href="ConnectValues.extensionDownload(origin)" data-action="download">
              <Download aria-hidden="true" />
              {{ i18n.t("connect.extension.download") }}
            </a>
          </Button>
        </div>
      </Step>
      <Step :number="2" :title="i18n.t('connect.extension.installStep')">
        <p v-if="signed" data-test="install" class="text-body text-muted-foreground">
          {{ i18n.t("connect.extension.signed") }}
        </p>
        <template v-else>
          <p data-test="install" class="text-body text-muted-foreground">
            {{ i18n.t("connect.extension.unsigned") }}
          </p>
          <CopyValue :label="i18n.t('connect.extension.debugging')" :value="debugging" />
          <p class="text-body text-muted-foreground">
            <I18nText message="connect.extension.forGood">
              <template #setting>
                <span class="text-foreground" translate="no">xpinstall.signatures.required</span>
              </template>
            </I18nText>
          </p>
        </template>
      </Step>
      <Step :number="3" :title="i18n.t('connect.extension.connectStep')">
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.extension.connect") }}
        </p>
      </Step>
    </StepList>
    <div class="flex min-w-0 flex-col gap-2" data-test="zen-spaces">
      <p class="text-label">{{ i18n.t("connect.extension.spaces") }}</p>
      <p class="text-body text-muted-foreground">
        {{ i18n.t("connect.extension.spacesDetail") }}
      </p>
    </div>
  </div>
</template>
