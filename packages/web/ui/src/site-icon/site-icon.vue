<script setup lang="ts">
import { reveal } from "../image-reveal/reveal";
import { computed, ref, watch } from "vue";
import CoverWell from "../cover/cover-well.vue";
import * as SiteCover from "../media-row/site-cover";

const props = defineProps<{
  url: string;
}>();

const failed = ref(false);
watch(
  () => props.url,
  () => (failed.value = false),
);
const host = computed(() => SiteCover.host(props.url));
const icon = computed(() => (failed.value ? null : SiteCover.favicon(props.url)));
</script>

<template>
  <img
    v-if="icon !== null"
    data-slot="site-icon"
    :src="icon"
    alt=""
    loading="lazy"
    decoding="async"
    referrerpolicy="no-referrer"
    class="size-5 shrink-0 rounded-[4px] object-contain image-in"
    @load="reveal"
    @error="failed = true"
  />
  <span
    v-else
    data-slot="site-icon"
    data-well=""
    aria-hidden="true"
    class="relative block size-5 shrink-0 overflow-hidden rounded-[4px]"
  >
    <CoverWell :seed="host" />
  </span>
</template>
