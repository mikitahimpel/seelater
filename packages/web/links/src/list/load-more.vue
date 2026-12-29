<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import { onBeforeUnmount, onMounted, useTemplateRef } from "vue";

const i18n = useI18n();

const props = defineProps<{ loading: boolean }>();
const emit = defineEmits<{ more: [] }>();

const more = () => {
  if (!props.loading) emit("more");
};

const sentinel = useTemplateRef<HTMLElement>("sentinel");
let observer: IntersectionObserver | undefined;
onMounted(() => {
  if (typeof IntersectionObserver === "undefined" || sentinel.value === null) return;
  observer = new IntersectionObserver((entries) => {
    if (entries.some((entry) => entry.isIntersecting)) more();
  });
  observer.observe(sentinel.value);
});
onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <div ref="sentinel" class="flex">
    <Button as-child>
      <button type="button" :disabled="loading" data-action="load-more" @click="more">
        {{ i18n.t(loading ? "links.loading" : "links.loadMore") }}
      </button>
    </Button>
  </div>
</template>
