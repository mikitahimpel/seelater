<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { DialogDescription } from "reka-ui";
import Dialog from "../dialog/dialog.vue";
import DialogContent from "../dialog/dialog-content.vue";
import DialogTitle from "../dialog/dialog-title.vue";

const i18n = useI18n();

defineProps<{ open: boolean; label: string }>();
const emit = defineEmits<{ "update:open": [open: boolean] }>();
defineSlots<{ input?: () => unknown; default?: () => unknown }>();
</script>

<template>
  <Dialog :open="open" @update:open="(next) => emit('update:open', next)">
    <DialogContent
      :show-close-button="false"
      data-slot="command-palette"
      class="top-[18%] max-h-[70vh] translate-y-0 grid-rows-[auto_minmax(0,1fr)] gap-0 overflow-hidden p-0 sm:max-w-xl"
    >
      <DialogTitle class="sr-only">{{ label }}</DialogTitle>
      <DialogDescription class="sr-only">{{ i18n.t("ui.commandPalette.hint") }}</DialogDescription>
      <div class="border-b border-hairline p-2"><slot name="input" /></div>
      <div class="min-h-0 overflow-y-auto p-1"><slot /></div>
    </DialogContent>
  </Dialog>
</template>
