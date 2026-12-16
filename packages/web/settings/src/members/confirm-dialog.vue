<script setup lang="ts">
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogClose from "@seelater/web-ui/dialog-close";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";

defineProps<{
  open: boolean;
  title: string;
  description: string;
  action: string;
  pendingAction: string;
  pending: boolean;
  error: string | undefined;
}>();
const emit = defineEmits<{ confirm: []; cancel: [] }>();
</script>

<template>
  <Dialog :open="open" @update:open="(value) => value || emit('cancel')">
    <DialogContent v-bind="{ role: 'alertdialog' }">
      <DialogHeader>
        <DialogTitle>{{ title }}</DialogTitle>
        <DialogDescription data-test="confirm-description">{{ description }}</DialogDescription>
      </DialogHeader>
      <p v-if="error" role="alert" class="text-body text-destructive">{{ error }}</p>
      <DialogFooter>
        <DialogClose as-child>
          <Button data-test="cancel">Cancel</Button>
        </DialogClose>
        <Button as-child variant="destructive">
          <button type="button" data-test="confirm" :disabled="pending" @click="emit('confirm')">
            {{ pending ? pendingAction : action }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
