<script setup lang="ts">
import * as AtomVue from "@effect/atom-vue";
import type * as Link from "@seelater/contracts-domain/link";
import ActionBar from "@seelater/web-ui/action-bar";
import Button from "@seelater/web-ui/button";
import Kbd from "@seelater/web-ui/kbd";
import * as Exit from "effect/Exit";
import { computed, onMounted, ref } from "vue";
import * as LinkStatusActions from "../link-status-actions.ts";
import * as LinksAtoms from "../links-atoms.ts";
import * as InboxShortcuts from "../list/inbox-shortcuts.ts";

const props = defineProps<{ link: Link.Link }>();

const toggleDone = AtomVue.useAtomSet(() => LinksAtoms.toggleDone, { mode: "promiseExit" });

const busy = ref(false);
const failed = ref(false);

const done = computed(() => LinkStatusActions.done(props.link));

const toggle = async () => {
  if (busy.value) return;
  busy.value = true;
  failed.value = false;
  const exit = await toggleDone(props.link);
  busy.value = false;
  failed.value = Exit.isFailure(exit);
};

const listen = AtomVue.useAtomSet(() => InboxShortcuts.listen);
onMounted(() =>
  listen({
    run: (command) => {
      if (command === "done") void toggle();
    },
  }),
);
</script>

<template>
  <div class="flex flex-col gap-2 max-sm:contents">
    <ActionBar label="Link actions">
      <Button as-child variant="secondary" size="sm">
        <button
          type="button"
          :disabled="busy"
          data-action="done"
          :aria-keyshortcuts="LinkStatusActions.keyshortcuts"
          @click="toggle"
        >
          <component :is="done.icon" aria-hidden="true" class="max-sm:hidden" />
          {{ done.label }}
          <Kbd class="hidden sm:inline-flex">{{ LinkStatusActions.doneKeys[0] }}</Kbd>
        </button>
      </Button>
    </ActionBar>
    <p v-if="failed" role="alert" class="text-meta text-destructive">
      That didn't work. Try again.
    </p>
  </div>
</template>
