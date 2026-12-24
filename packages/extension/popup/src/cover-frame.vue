<script setup lang="ts">
import type * as Link from "@seelater/contracts-domain/link";
import { computed, ref } from "vue";
import * as CoverLayout from "./cover-layout.ts";
import { reveal } from "@seelater/ext-look/image-reveal";
import WellCover from "./well-cover.vue";

const props = defineProps<{
  frame: CoverLayout.Frame;
  host: string;
  cover: Link.Cover | null;
  imageUrl: string | null;
}>();

const failed = ref<string | null>(null);
const picture = computed(() => {
  const found = CoverLayout.source(props.cover, props.imageUrl, props.frame);
  return found !== null && found.url !== failed.value ? found : null;
});
const size = computed(() => `${(picture.value?.scale ?? 1) * 100}%`);
</script>

<template>
  <span
    :class="['frame', `frame-${frame}`]"
    :style="{ background: picture?.edgeColor ?? undefined }"
  >
    <img
      v-if="picture"
      :class="['picture', 'image-in', picture.mode]"
      :src="picture.url"
      :style="picture.mode === 'fill' ? undefined : { width: size, height: size }"
      alt=""
      loading="lazy"
      referrerpolicy="no-referrer"
      @load="reveal"
      @error="failed = picture.url"
    />
    <WellCover v-else :host="host" />
  </span>
</template>

<style scoped>
.frame {
  position: relative;
  display: flex;
  flex-shrink: 0;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  background: var(--skeleton);
}
.frame-thumbnail {
  width: 44px;
  height: 44px;
  border-radius: 22%;
}
.frame-card {
  width: 80px;
  height: 60px;
  border-radius: 12px;
}
.frame::after {
  position: absolute;
  inset: 0;
  border: 0.5px solid color-mix(in srgb, var(--foreground) 10%, transparent);
  border-radius: inherit;
  content: "";
}
.picture.fill {
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.picture.inset,
.picture.logo {
  object-fit: contain;
}
</style>
