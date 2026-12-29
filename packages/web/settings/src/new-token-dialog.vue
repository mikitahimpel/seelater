<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import type * as ApiToken from "@seelater/contracts-domain/api-token";
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";
import Input from "@seelater/web-ui/input";
import * as Redacted from "effect/Redacted";

const i18n = useI18n();

defineProps<{
  token: ApiToken.CreatedApiToken | undefined;
  deviceName: string | undefined;
  copy: "idle" | "copied" | "failed";
}>();
const emit = defineEmits<{ copy: []; dismiss: [] }>();
</script>

<template>
  <Dialog :open="token !== undefined" @update:open="(open) => open || emit('dismiss')">
    <DialogContent>
      <DialogHeader>
        <DialogTitle>{{
          deviceName
            ? i18n.t("settings.token.newFor", { device: deviceName })
            : i18n.t("settings.token.new")
        }}</DialogTitle>
        <DialogDescription data-test="token-warning">
          {{ i18n.t("settings.token.warning") }}
        </DialogDescription>
      </DialogHeader>
      <div v-if="token" class="flex gap-2">
        <Input
          :model-value="Redacted.value(token.token)"
          mono
          v-bind="{
            readonly: true,
            'aria-label': i18n.t('settings.token.label'),
            spellcheck: false,
            'data-test': 'token-plaintext',
          }"
        />
        <Button as-child>
          <button type="button" data-test="copy-token" @click="emit('copy')">
            {{ i18n.t(copy === "copied" ? "connect.copy.copied" : "connect.copy.action") }}
          </button>
        </Button>
      </div>
      <p v-if="copy === 'failed'" role="alert" class="text-body text-destructive">
        {{ i18n.t("settings.token.copyFailed") }}
      </p>
      <DialogFooter>
        <Button as-child variant="primary">
          <button type="button" data-test="dismiss-token" @click="emit('dismiss')">
            {{ i18n.t("settings.done") }}
          </button>
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
