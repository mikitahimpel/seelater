<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { useAtomValue } from "@effect/atom-vue";
import Step from "@seelater/web-ui/step";
import StepList from "@seelater/web-ui/step-list";
import * as DateTime from "effect/DateTime";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import * as ConnectAtoms from "../connect-atoms.ts";
import CopyValue from "./copy-value.vue";
import GuideWait from "./guide-wait.vue";

const i18n = useI18n();

const info = useAtomValue(() => ConnectAtoms.info);
const mcpUrl = computed(() =>
  AsyncResult.isSuccess(info.value) ? info.value.value.mcpUrl : undefined,
);
const since = DateTime.nowUnsafe();
</script>

<template>
  <div class="flex min-w-0 flex-col gap-6" data-guide="claude">
    <StepList>
      <Step :number="1" :title="i18n.t('connect.claude.copyStep')">
        <CopyValue
          v-if="typeof mcpUrl === 'string'"
          :label="i18n.t('connect.claude.url')"
          :value="mcpUrl"
        />
        <p v-else-if="mcpUrl === null" role="alert" class="text-body text-muted-foreground">
          {{ i18n.t("connect.claude.noMcp") }}
        </p>
        <p v-else-if="AsyncResult.isFailure(info)" role="alert" class="text-body text-destructive">
          {{ i18n.t("connect.claude.loadFailed") }}
        </p>
        <p v-else aria-busy="true" class="text-body text-muted-foreground">
          {{ i18n.t("connect.loading") }}
        </p>
      </Step>
      <Step :number="2" :title="i18n.t('connect.claudeCard.addStep')">
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.claude.addDetail") }}
        </p>
      </Step>
      <Step :number="3" :title="i18n.t('connect.claude.tryStep')">
        <p class="text-body text-muted-foreground">
          {{ i18n.t("connect.claude.tryDetail") }}
        </p>
        <GuideWait
          :awaited="{ _tag: 'Claude', since }"
          :waiting="i18n.t('connect.claude.waiting')"
        />
      </Step>
    </StepList>
  </div>
</template>
