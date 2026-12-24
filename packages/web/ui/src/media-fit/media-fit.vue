<script setup lang="ts">
import { reveal } from "../image-reveal/reveal";
import { computed, ref, watch } from "vue";
import * as MediaShape from "./media-shape";

const props = withDefaults(
  defineProps<{
    src?: string | null | undefined;
    aspect?: number | null | undefined;
    box?: number;
    fit?: "auto" | "contain" | "cover";
    lazy?: boolean;
  }>(),
  { src: undefined, aspect: undefined, box: MediaShape.wide, fit: "auto", lazy: true },
);
const emit = defineEmits<{
  error: [];
  load: [size: { readonly width: number; readonly height: number }];
}>();

const measured = ref<number>();
const natural = ref<{ readonly width: number; readonly height: number }>();
watch(
  () => props.src,
  () => {
    measured.value = undefined;
    natural.value = undefined;
  },
);
const onLoad = (event: Event) => {
  reveal(event);
  const image = event.target as HTMLImageElement;
  measured.value = MediaShape.ratio(image.naturalWidth, image.naturalHeight);
  natural.value = { width: image.naturalWidth, height: image.naturalHeight };
  emit("load", { width: image.naturalWidth, height: image.naturalHeight });
};

const shape = computed(() =>
  typeof props.aspect === "number" && props.aspect > 0 ? props.aspect : measured.value,
);
const frame = computed(() =>
  props.fit === "cover" || shape.value === undefined
    ? undefined
    : props.fit === "contain" || MediaShape.fit(shape.value, props.box) === "contain"
      ? shape.value
      : undefined,
);
const reach = (pixels: number) => `calc(${pixels * MediaShape.maxUpscale}px / var(--dpr))`;
const small = computed(
  () => natural.value !== undefined && natural.value.width < MediaShape.sharpWidth,
);
const frameStyle = computed(() => {
  const picture = natural.value;
  const cap = small.value && picture !== undefined ? reach(picture.width) : undefined;
  if (frame.value !== undefined) {
    return {
      width: `min(100cqw, 100cqh * ${frame.value}${cap === undefined ? "" : `, ${cap}`})`,
      aspectRatio: String(frame.value),
    };
  }
  if (cap === undefined || picture === undefined) return undefined;
  return { width: `min(100%, ${cap})`, height: `min(100%, ${reach(picture.height)})` };
});
const sized = computed(() => frame.value === undefined && !small.value);
const hasImage = computed(() => typeof props.src === "string" && props.src !== "");
</script>

<template>
  <span
    data-slot="media-fit"
    :data-fit="frame === undefined ? 'cover' : 'contain'"
    :data-capped="small ? '' : undefined"
    class="absolute inset-0 block overflow-hidden [container-type:size]"
  >
    <img
      v-if="hasImage && (frame !== undefined || small)"
      data-slot="media-fit-backdrop"
      :src="src!"
      alt=""
      aria-hidden="true"
      :loading="lazy ? 'lazy' : undefined"
      decoding="async"
      referrerpolicy="no-referrer"
      class="media-backdrop absolute inset-0 size-full object-cover image-in"
      @load="reveal"
    />
    <span
      data-slot="media-fit-frame"
      :style="frameStyle"
      :class="[
        'absolute top-1/2 left-1/2 block -translate-x-1/2 -translate-y-1/2 overflow-hidden',
        sized && 'size-full',
      ]"
    >
      <img
        v-if="hasImage"
        data-slot="media-fit-image"
        :src="src!"
        alt=""
        :loading="lazy ? 'lazy' : undefined"
        decoding="async"
        referrerpolicy="no-referrer"
        class="block size-full object-cover object-[50%_30%] image-in"
        @load="onLoad"
        @error="emit('error')"
      />
      <slot />
    </span>
  </span>
</template>
