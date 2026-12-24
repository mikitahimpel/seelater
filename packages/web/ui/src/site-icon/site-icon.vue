<script setup lang="ts">
import { reveal } from "../image-reveal/reveal";
import { computed, ref, watch } from "vue";
import CoverWell from "../cover/cover-well.vue";
import * as SiteCover from "../media-row/site-cover";

const props = defineProps<{
  url: string;
}>();

const step = ref(0);
watch(
  () => props.url,
  () => (step.value = 0),
);
const host = computed(() => SiteCover.host(props.url));
const icon = computed(() => SiteCover.siteIcons(props.url)[step.value] ?? null);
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
    @error="step += 1"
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
