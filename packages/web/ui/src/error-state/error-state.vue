<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import type { HTMLAttributes } from "vue";
import Button from "../button/button.vue";
import EmptyState from "../empty-state/empty-state.vue";

const i18n = useI18n();

const props = defineProps<{
  title: string;
  description?: string;
  retryLabel?: string;
  class?: HTMLAttributes["class"];
}>();

const emit = defineEmits<{ retry: [] }>();
</script>

<template>
  <EmptyState
    data-state="error"
    v-bind="{ role: 'alert' }"
    :title="props.title"
    :description="props.description ?? i18n.t('ui.error.description')"
    :class="props.class"
  >
    <template #action>
      <Button as-child variant="raised">
        <button type="button" data-action="retry" @click="emit('retry')">
          {{ props.retryLabel ?? i18n.t("ui.error.retry") }}
        </button>
      </Button>
    </template>
  </EmptyState>
</template>
