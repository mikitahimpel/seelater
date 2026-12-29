<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import type * as Link from "@seelater/contracts-domain/link";
import Button from "@seelater/web-ui/button";
import Kbd from "@seelater/web-ui/kbd";
import * as Exit from "effect/Exit";
import { computed, ref } from "vue";
import LinkDeleteButton from "./link-delete-button.vue";
import * as LinkStatusActions from "./link-status-actions.ts";
import * as LinksAtoms from "./links-atoms.ts";

const i18n = useI18n();

const props = defineProps<{ link: Link.Link; afterRemove?: () => void; shortcuts?: boolean }>();

const toggleDone = AtomVue.useAtomSet(() => LinksAtoms.toggleDone, { mode: "promiseExit" });

const busy = ref(false);
const failed = ref(false);

const done = computed(() => LinkStatusActions.done(props.link));

const toggle = async () => {
  busy.value = true;
  failed.value = false;
  const exit = await toggleDone(props.link);
  busy.value = false;
  failed.value = Exit.isFailure(exit);
};
</script>

<template>
  <div class="flex flex-wrap items-center gap-2">
    <Button as-child variant="ghost" size="sm">
      <button
        type="button"
        :disabled="busy"
        data-action="done"
        :aria-keyshortcuts="shortcuts ? LinkStatusActions.keyshortcuts : undefined"
        @click="toggle"
      >
        <component :is="done.icon" aria-hidden="true" />
        {{ i18n.t(done.label) }}
        <Kbd v-if="shortcuts" class="hidden sm:inline-flex">{{
          LinkStatusActions.doneKeys[0]
        }}</Kbd>
      </button>
    </Button>
    <LinkDeleteButton
      v-model:busy="busy"
      v-model:failed="failed"
      :link="link"
      v-bind="afterRemove === undefined ? {} : { afterRemove }"
    />
    <span v-if="failed" role="alert" class="text-meta text-destructive">
      {{ i18n.t("links.failed") }}
    </span>
  </div>
</template>
