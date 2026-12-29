<script setup lang="ts">
import { useAtomSet } from "@effect/atom-vue";
import { useI18n } from "@seelater/web-i18n/i18n";
import { Check, Copy } from "@lucide/vue";
import Button from "@seelater/web-ui/button";
import Input from "@seelater/web-ui/input";
import * as Exit from "effect/Exit";
import { ref, watch } from "vue";
import * as ConnectAtoms from "../connect-atoms.ts";

const props = defineProps<{
  label: string;
  value: string;
}>();

const i18n = useI18n();
const copy = useAtomSet(() => ConnectAtoms.copy, { mode: "promiseExit" });
const state = ref<"idle" | "copied" | "failed">("idle");
watch(
  () => props.value,
  () => (state.value = "idle"),
);
const copyValue = async () => {
  state.value = Exit.isSuccess(await copy(props.value)) ? "copied" : "failed";
};
</script>

<template>
  <div class="flex min-w-0 flex-col gap-1">
    <div class="flex min-w-0 items-center gap-2" :data-copy="label">
      <Input
        :model-value="value"
        size="sm"
        mono
        class="min-w-0 flex-1"
        v-bind="{ readonly: true, 'aria-label': label, spellcheck: false }"
      />
      <Button as-child variant="secondary" size="sm">
        <button
          type="button"
          data-action="copy"
          :aria-label="i18n.t('connect.copy.label', { label })"
          @click="copyValue"
        >
          <Check v-if="state === 'copied'" :size="16" aria-hidden="true" />
          <Copy v-else :size="16" aria-hidden="true" />
          {{ i18n.t(state === "copied" ? "connect.copy.copied" : "connect.copy.action") }}
        </button>
      </Button>
    </div>
    <p v-if="state === 'failed'" role="alert" class="text-meta text-destructive">
      {{ i18n.t("connect.copy.failed") }}
    </p>
  </div>
</template>
