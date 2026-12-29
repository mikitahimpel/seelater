<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";
import Input from "@seelater/web-ui/input";

const i18n = useI18n();

defineProps<{
  link: string | undefined;
  copy: "idle" | "copied" | "failed";
}>();
const emit = defineEmits<{ copy: []; dismiss: [] }>();
</script>

<template>
  <Dialog :open="link !== undefined" @update:open="(open) => open || emit('dismiss')">
    <DialogContent>
      <DialogHeader>
        <DialogTitle>{{ i18n.t("settings.members.inviteLink") }}</DialogTitle>
        <DialogDescription data-test="invite-warning">
          {{ i18n.t("settings.invite.description") }}
        </DialogDescription>
      </DialogHeader>
      <div v-if="link" class="flex gap-2">
        <Input
          :model-value="link"
          mono
          v-bind="{
            readonly: true,
            'aria-label': i18n.t('settings.members.inviteLink'),
            spellcheck: false,
            'data-test': 'invite-link',
          }"
        />
        <Button as-child>
          <button type="button" data-test="copy-invite" @click="emit('copy')">
            {{ i18n.t(copy === "copied" ? "connect.copy.copied" : "connect.copy.action") }}
          </button>
        </Button>
      </div>
      <p v-if="copy === 'failed'" role="alert" class="text-body text-destructive">
        {{ i18n.t("settings.invite.copyFailed") }}
      </p>
      <DialogFooter>
        <Button as-child variant="primary">
          <button type="button" data-test="dismiss-invite" @click="emit('dismiss')">
            {{ i18n.t("settings.done") }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
