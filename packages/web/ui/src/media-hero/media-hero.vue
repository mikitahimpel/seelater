<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { Play } from "@lucide/vue";
import { computed, ref, watch } from "vue";
import CoverArt from "../cover/cover-art.vue";
import * as CoverLayout from "../cover/cover-layout";
import CoverWell from "../cover/cover-well.vue";
import MediaFit from "../media-fit/media-fit.vue";
import * as MediaShape from "../media-fit/media-shape";
import * as SiteCover from "../media-row/site-cover";

const i18n = useI18n();

export interface HeroCover {
  readonly kind: CoverLayout.CoverKind;
  readonly width: number | null;
  readonly height: number | null;
  readonly edgeColor: string | null;
}

const props = withDefaults(
  defineProps<{
    src?: string | null | undefined;
    aspect?: number | undefined;
    url?: string | undefined;
    cover?: HeroCover | null | undefined;
    embed?: string | undefined;
    title?: string | undefined;
  }>(),
  {
    src: undefined,
    aspect: undefined,
    url: undefined,
    cover: undefined,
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

const playing = ref(false);
watch(
  () => props.embed,
  () => (playing.value = false),
);
const player = computed(() => (playing.value ? props.embed : undefined));
const play = () => {
  if (props.embed !== undefined) playing.value = true;
};

const empty = computed(() => image.value === undefined && player.value === undefined);
const kind = computed(() => props.cover?.kind ?? "photo");
const framed = computed(
  () =>
    image.value !== undefined &&
    player.value === undefined &&
    props.embed === undefined &&
    kind.value !== "photo",
);
const pictureAspect = computed(() => {
  const width = props.cover?.width;
  const height = props.cover?.height;
  return typeof width === "number" && typeof height === "number" && height > 0
    ? width / height
    : (props.aspect ?? 1.5);
});
const frameAspect = computed(
  () => CoverLayout.layout(kind.value, pictureAspect.value, "hero").frameAspect,
);

const box = computed(() =>
  empty.value
    ? CoverLayout.heroWellAspect
    : framed.value
      ? (frameAspect.value ?? CoverLayout.heroWellAspect)
      : MediaShape.box(props.aspect),
);
const boxStyle = computed(() => ({
  aspectRatio: String(box.value),
  maxHeight: MediaShape.maxHeight,
}));
</script>

<template>
  <div
    data-slot="media-hero"
    :data-empty="image === undefined ? '' : undefined"
    :data-playing="player === undefined ? undefined : ''"
    :style="boxStyle"
    :class="[
      'relative flex flex-col items-center justify-center gap-2 overflow-hidden rounded-[28px] bg-sunken after:pointer-events-none after:absolute after:inset-0 after:rounded-[28px] after:border-[0.5px] after:border-foreground/10 max-sm:-mx-4 max-sm:rounded-none max-sm:after:hidden',
      embed !== undefined && player === undefined && 'cursor-pointer',
    ]"
    @click="play"
  >
    <CoverWell v-if="empty" :seed="host" />
    <CoverArt
      v-else-if="framed"
      :src="image"
      :url="url"
      :kind="kind"
      :width="cover?.width"
      :height="cover?.height"
      :edge-color="cover?.edgeColor"
      frame="hero"
      class="absolute inset-0 rounded-none"
    />
    <MediaFit
      v-else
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
        :title="title ?? i18n.t('ui.media.videoPlayer')"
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
    <button
      v-if="embed !== undefined && player === undefined"
      type="button"
      data-slot="media-hero-play"
      :aria-label="
        title === undefined
          ? i18n.t('ui.media.playVideo')
          : i18n.t('ui.media.play', { name: title })
      "
      class="relative hit-area flex h-control-lg w-16 shrink-0 cursor-pointer items-center justify-center rounded-control bg-black/70 text-white transition-colors hover:bg-black/85"
      @click.stop="play"
    >
      <Play aria-hidden="true" class="size-5 fill-current" />
    </button>
  </div>
</template>
