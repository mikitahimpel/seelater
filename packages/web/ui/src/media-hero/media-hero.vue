<script setup lang="ts">
import { Play } from "@lucide/vue";
import { computed, ref, watch } from "vue";
import MediaFit from "../media-fit/media-fit.vue";
import * as MediaShape from "../media-fit/media-shape";
import * as SiteCover from "../media-row/site-cover";

const props = withDefaults(
  defineProps<{
    src?: string | null | undefined;
    aspect?: number | undefined;
    url?: string | undefined;
    initial?: string | undefined;
    embed?: string | undefined;
    title?: string | undefined;
  }>(),
  {
    src: undefined,
    aspect: undefined,
    url: undefined,
    initial: undefined,
    embed: undefined,
    title: undefined,
  },
);

const failed = ref(false);
watch(
  () => props.src,
  () => (failed.value = false),
);
const image = computed(() =>
  props.src === undefined || props.src === null || props.src === "" || failed.value
    ? undefined
    : props.src,
);

const host = computed(() => (props.url === undefined ? "" : SiteCover.host(props.url)));
const iconFailed = ref(false);
watch(
  () => props.url,
  () => (iconFailed.value = false),
);
const icon = computed(() =>
  props.url === undefined || iconFailed.value ? null : SiteCover.favicon(props.url),
);
const letter = computed(() => (props.initial ?? host.value).slice(0, 1));

const playing = ref(false);
watch(
  () => props.embed,
  () => (playing.value = false),
);
const player = computed(() => (playing.value ? props.embed : undefined));
const play = () => {
  if (props.embed !== undefined) playing.value = true;
};

const box = computed(() => MediaShape.box(props.aspect));
const boxStyle = computed(() => ({
  aspectRatio: String(box.value),
  maxHeight: MediaShape.maxHeight,
}));

const cover = computed(() => image.value === undefined && player.value === undefined);
const coverStyle = computed(() =>
  cover.value && host.value !== ""
    ? { "--cover-hue": String(SiteCover.hue(host.value)) }
    : undefined,
);
</script>

<template>
  <div
    data-slot="media-hero"
    :data-empty="image === undefined ? '' : undefined"
    :data-cover="coverStyle === undefined ? undefined : ''"
    :data-playing="player === undefined ? undefined : ''"
    :style="[boxStyle, coverStyle]"
    :class="[
      'relative flex flex-col items-center justify-center gap-2 overflow-hidden rounded-surface after:pointer-events-none after:absolute after:inset-0 after:rounded-surface after:border after:border-foreground/10 max-sm:-mx-4 max-sm:rounded-none max-sm:after:hidden',
      coverStyle === undefined ? 'bg-sunken text-muted-foreground' : 'media-cover',
      embed !== undefined && player === undefined && 'cursor-pointer',
    ]"
    @click="play"
  >
    <MediaFit
      v-if="image !== undefined || player !== undefined"
      :src="player !== undefined && aspect === undefined ? undefined : image"
      :aspect="aspect"
      :box="box"
      :fit="aspect === undefined ? 'auto' : 'contain'"
      :lazy="false"
      @error="failed = true"
    >
      <iframe
        v-if="player !== undefined"
        data-slot="media-hero-player"
        :src="player"
        :title="title ?? 'Video player'"
        allow="
          accelerometer;
          autoplay;
          clipboard-write;
          encrypted-media;
          gyroscope;
          picture-in-picture;
          web-share;
        "
        allowfullscreen
        referrerpolicy="strict-origin-when-cross-origin"
        class="absolute inset-0 size-full border-0"
      />
    </MediaFit>
    <template v-if="player === undefined">
      <button
        v-if="embed !== undefined"
        type="button"
        data-slot="media-hero-play"
        :aria-label="title === undefined ? 'Play video' : `Play ${title}`"
        class="relative hit-area flex h-control-lg w-16 shrink-0 cursor-pointer items-center justify-center rounded-control bg-black/70 text-white transition-colors hover:bg-black/85"
        @click.stop="play"
      >
        <Play aria-hidden="true" class="size-5 fill-current" />
      </button>
      <template v-if="image === undefined">
        <template v-if="embed === undefined">
          <img
            v-if="icon !== null"
            data-slot="media-cover-icon"
            :src="icon"
            alt=""
            decoding="async"
            referrerpolicy="no-referrer"
            class="size-12 rounded-control object-contain"
            @error="iconFailed = true"
          />
          <span
            v-else
            data-slot="media-cover-initial"
            aria-hidden="true"
            class="text-title uppercase"
            >{{ letter }}</span
          >
        </template>
        <span
          v-if="host !== ''"
          data-slot="media-cover-host"
          aria-hidden="true"
          class="max-w-full truncate px-4 text-label"
          >{{ host }}</span
        >
      </template>
    </template>
  </div>
</template>
