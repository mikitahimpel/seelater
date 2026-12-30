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

const i18n = useI18n();

defineProps<{ deviceName: string | undefined; pending: boolean; error: string | undefined }>();
const emit = defineEmits<{ confirm: []; cancel: [] }>();
</script>

<template>
  <Dialog :open="deviceName !== undefined" @update:open="(open) => open || emit('cancel')">
    <DialogContent v-bind="{ role: 'alertdialog' }">
      <DialogHeader>
        <DialogTitle>{{ i18n.t("settings.token.revokeTitle") }}</DialogTitle>
        <DialogDescription>
          {{ i18n.t("settings.token.revokeDescription", { device: deviceName ?? "" }) }}
        </DialogDescription>
      </DialogHeader>
      <p v-if="error" role="alert" class="text-body text-destructive">{{ error }}</p>
      <DialogFooter>
        <DialogClose as-child>
          <Button data-test="cancel-revoke">{{ i18n.t("settings.cancel") }}</Button>
        </DialogClose>
        <Button as-child variant="destructive">
          <button
            type="button"
            data-test="confirm-revoke"
            :disabled="pending"
            @click="emit('confirm')"
          >
            {{ i18n.t(pending ? "settings.revoking" : "settings.revoke") }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
