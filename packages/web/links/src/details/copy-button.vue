<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { Check, Copy } from "@lucide/vue";
import Button from "@seelater/web-ui/button";
import * as Exit from "effect/Exit";
import { ref, watch } from "vue";
import * as LinksAtoms from "../links-atoms.ts";

const i18n = useI18n();

const props = defineProps<{
  label: string;
  value: string;
  text?: string;
}>();

const copy = AtomVue.useAtomSet(() => LinksAtoms.copy, { mode: "promiseExit" });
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
  <Button
    as-child
    :variant="text === undefined ? 'ghost' : 'secondary'"
    :size="text === undefined ? 'icon-sm' : 'md'"
  >
    <button
      type="button"
      data-action="copy"
      :data-state="state"
      :aria-label="
        i18n.t(
          state === 'copied'
            ? 'links.copy.copied'
            : state === 'failed'
              ? 'links.copy.failed'
              : 'links.copy.copy',
          { thing: label },
        )
      "
      :title="i18n.t(state === 'failed' ? 'links.copy.titleFailed' : 'links.copy.title')"
      @click="copyValue"
    >
      <Check v-if="state === 'copied'" aria-hidden="true" />
      <Copy v-else aria-hidden="true" />
      <template v-if="text !== undefined">{{
        state === "copied" ? i18n.t("links.copy.done") : text
      }}</template>
    </button>
  </Button>
</template>
