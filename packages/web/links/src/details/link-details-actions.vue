<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import type * as Device from "@seelater/contracts-domain/device";
import type * as Link from "@seelater/contracts-domain/link";
import ActionBar from "@seelater/web-ui/action-bar";
import Button from "@seelater/web-ui/button";
import Kbd from "@seelater/web-ui/kbd";
import * as Exit from "effect/Exit";
import { computed, onMounted, ref } from "vue";
import * as LinkStatusActions from "../link-status-actions.ts";
import * as LinkDisplay from "../link-display.ts";
import * as LinksAtoms from "../links-atoms.ts";
import * as DetailsShortcuts from "./details-shortcuts.ts";
import EditLinkDialog from "./edit-link-dialog.vue";
import LinkMenu from "./link-menu.vue";

const i18n = useI18n();

const props = defineProps<{ link: Link.Link }>();
const emit = defineEmits<{ open: [] }>();

const toggleDone = AtomVue.useAtomSet(() => LinksAtoms.toggleDone, { mode: "promiseExit" });
const shareLink = AtomVue.useAtomSet(() => LinksAtoms.shareLink);
const share = (link: Link.Link) => shareLink({ link, title: LinkDisplay.title(link, i18n) });
const openOnDevice = AtomVue.useAtomSet(() => LinksAtoms.openOnDevice, { mode: "promiseExit" });

const busy = ref(false);
const failed = ref(false);
const editing = ref(false);
const sentTo = ref<string>();

const done = computed(() => LinkStatusActions.done(props.link));

const toggle = async () => {
  if (busy.value) return;
  busy.value = true;
  failed.value = false;
  const exit = await toggleDone(props.link);
  busy.value = false;
  failed.value = Exit.isFailure(exit);
};

const openOn = async (device: Device.Device) => {
  failed.value = false;
  sentTo.value = undefined;
  const exit = await openOnDevice({ deviceId: device.id, link: props.link });
  if (Exit.isSuccess(exit)) sentTo.value = device.name;
  else failed.value = true;
};

const listen = AtomVue.useAtomSet(() => DetailsShortcuts.listen);
onMounted(() =>
  listen({
    run: (command) => {
      if (command === "done") void toggle();
      else if (command === "edit") editing.value = true;
      else if (command === "share") share(props.link);
      else emit("open");
    },
  }),
);
</script>

<template>
  <div class="flex flex-col gap-2 max-sm:contents">
    <ActionBar :label="i18n.t('links.details.actions')">
      <Button as-child variant="secondary" size="sm">
        <button
          type="button"
          :disabled="busy"
          data-action="done"
          :aria-keyshortcuts="LinkStatusActions.doneKeys[1]"
          @click="toggle"
        >
          <component :is="done.icon" aria-hidden="true" class="max-sm:hidden" />
          {{ i18n.t(done.label) }}
          <Kbd class="hidden sm:inline-flex">{{ LinkStatusActions.doneKeys[1] }}</Kbd>
        </button>
      </Button>
      <LinkMenu @edit="editing = true" @share="share(link)" @open-on="openOn" />
    </ActionBar>
    <p v-if="sentTo !== undefined" role="status" class="text-meta text-muted-foreground">
      {{ i18n.t("links.details.sentTo", { device: sentTo }) }}
    </p>
    <p v-if="failed" role="alert" class="text-meta text-destructive">
      {{ i18n.t("links.failed") }}
    </p>
    <EditLinkDialog :open="editing" :link="link" @close="editing = false" />
  </div>
</template>
