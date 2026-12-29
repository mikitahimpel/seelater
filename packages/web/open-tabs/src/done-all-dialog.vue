<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogClose from "@seelater/web-ui/dialog-close";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";
import * as OpenTabsView from "./open-tabs-view.ts";

const i18n = useI18n();

defineProps<{ open: boolean; count: number }>();
const emit = defineEmits<{ confirm: []; cancel: [] }>();
</script>

<template>
  <Dialog :open="open" @update:open="(next) => next || emit('cancel')">
    <DialogContent v-bind="{ role: 'alertdialog' }">
      <DialogHeader>
        <DialogTitle>{{ i18n.t("tabs.doneAll.title", { count }) }}</DialogTitle>
        <DialogDescription>
          {{ i18n.t("tabs.doneAll.description", { days: OpenTabsView.staleAfterDays }) }}
        </DialogDescription>
      </DialogHeader>
      <DialogFooter>
        <DialogClose as-child>
          <Button data-action="cancel-done-all">{{ i18n.t("tabs.doneAll.cancel") }}</Button>
        </DialogClose>
        <Button as-child variant="primary">
          <button type="button" data-action="confirm-done-all" @click="emit('confirm')">
            {{ i18n.t("tabs.doneAll.confirm", { count }) }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
