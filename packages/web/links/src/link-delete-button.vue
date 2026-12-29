<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { Trash2 } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogClose from "@seelater/web-ui/dialog-close";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";
import * as Exit from "effect/Exit";
import { ref } from "vue";
import * as LinkDisplay from "./link-display.ts";
import * as LinksAtoms from "./links-atoms.ts";

const i18n = useI18n();

const props = withDefaults(
  defineProps<{
    link: Link.Link;
    afterRemove?: () => void;
    variant?: "ghost" | "destructive";
  }>(),
  { variant: "ghost" },
);
const busy = defineModel<boolean>("busy", { default: false });
const failed = defineModel<boolean>("failed", { default: false });

const remove = AtomVue.useAtomSet(() => LinksAtoms.remove, { mode: "promiseExit" });
const confirming = ref(false);

const confirmRemove = async () => {
  confirming.value = false;
  busy.value = true;
  failed.value = false;
  const exit = await remove(props.link.id);
  busy.value = false;
  failed.value = Exit.isFailure(exit);
  if (Exit.isSuccess(exit)) props.afterRemove?.();
};
</script>

<template>
  <Dialog v-model:open="confirming">
    <Button as-child :variant="variant" size="sm">
      <button type="button" :disabled="busy" data-action="delete" @click="confirming = true">
        <Trash2 aria-hidden="true" />
        {{ i18n.t("links.delete.action") }}
      </button>
    </Button>
    <DialogContent>
      <DialogHeader>
        <DialogTitle>{{ i18n.t("links.delete.title") }}</DialogTitle>
        <DialogDescription>
          {{ i18n.t("links.delete.description", { title: LinkDisplay.title(link, i18n) }) }}
        </DialogDescription>
      </DialogHeader>
      <DialogFooter>
        <DialogClose as-child>
          <Button>{{ i18n.t("links.cancel") }}</Button>
        </DialogClose>
        <Button as-child variant="destructive">
          <button type="button" data-action="confirm-delete" @click="confirmRemove">
            {{ i18n.t("links.delete.action") }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
