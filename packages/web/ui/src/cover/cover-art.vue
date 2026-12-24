<script setup lang="ts">
import { computed, ref, watch } from "vue";
import MediaFit from "../media-fit/media-fit.vue";
import * as MediaShape from "../media-fit/media-shape";
import * as SiteCover from "../media-row/site-cover";
import { reveal } from "../image-reveal/reveal";
import CoverWell from "./cover-well.vue";
import * as CoverLayout from "./cover-layout";

const props = withDefaults(
  defineProps<{
    src?: string | null | undefined;
    url?: string | undefined;
    kind?: CoverLayout.CoverKind | null | undefined;
    width?: number | null | undefined;
    height?: number | null | undefined;
    edgeColor?: string | null | undefined;
    aspect?: number | null | undefined;
    frame?: CoverLayout.CoverFrame;
  }>(),
  {
    src: undefined,
    url: undefined,
    kind: undefined,
    width: undefined,
    height: undefined,
    edgeColor: undefined,
    aspect: undefined,
    frame: "thumbnail",
  },
);

const failed = ref(false);
const measured = ref<{ readonly width: number; readonly height: number }>();
watch(
  () => props.src,
  () => {
    failed.value = false;
    measured.value = undefined;
  },
);

const hasSrc = computed(() => typeof props.src === "string" && props.src !== "");
const accepted = computed(() => {
  const width = props.width ?? measured.value?.width ?? null;
  const height = props.height ?? measured.value?.height ?? null;
  return CoverLayout.acceptsPicture(width, height);
});
const usable = computed(() => hasSrc.value && !failed.value && accepted.value);
const kind = computed<CoverLayout.CoverKind | null>(() =>
  usable.value ? (props.kind ?? "photo") : null,
);
const pictureAspect = computed(() => {
  const width = props.width ?? measured.value?.width;
  const height = props.height ?? measured.value?.height;
  return typeof width === "number" && typeof height === "number" && height > 0
    ? width / height
    : (props.aspect ?? 1.5);
});
const layout = computed(() => CoverLayout.layout(kind.value, pictureAspect.value, props.frame));
const treatment = computed(() => layout.value.treatment);

const host = computed(() => (props.url === undefined ? "" : SiteCover.host(props.url)));
const iconStep = ref(0);
const iconWidth = ref<number>();
watch(
  () => props.url,
  () => {
    iconStep.value = 0;
    iconWidth.value = undefined;
  },
);
const icon = computed(() =>
  props.url === undefined ? null : (SiteCover.siteIcons(props.url)[iconStep.value] ?? null),
);
const nextIcon = () => {
  iconStep.value += 1;
  iconWidth.value = undefined;
};
const onIconLoad = (event: Event) => {
  reveal(event);
  iconWidth.value = (event.target as HTMLImageElement).naturalWidth;
};

const edge = computed(() => props.edgeColor ?? undefined);
const surface = computed(() => (edge.value === undefined ? undefined : { background: edge.value }));
const insetStyle = computed(() => {
  const t = treatment.value;
  return t._tag === "fit"
    ? { inset: `max(${t.inset * 100}%, ${CoverLayout.minimumInset}px)` }
    : undefined;
});
const shareStyle = computed(() => {
  const t = treatment.value;
  return t._tag === "centred" || t._tag === "siteIcon"
    ? { width: `${t.share * 100}%`, height: `${t.share * 100}%` }
    : undefined;
});
const iconStyle = computed(() => {
  const share = shareStyle.value;
  if (share === undefined || iconWidth.value === undefined) return share;
  const reach = `calc(${iconWidth.value * MediaShape.maxUpscale}px / var(--dpr))`;
  return { ...share, maxWidth: reach, maxHeight: reach };
});

const onLoad = (event: Event) => {
  reveal(event);
  const image = event.target as HTMLImageElement;
  measured.value = { width: image.naturalWidth, height: image.naturalHeight };
};

const radius = {
  thumbnail: "rounded-[14px] sm:rounded-[20px]",
  card: "rounded-[18px]",
  hero: "rounded-[28px]",
} as const;
</script>

<template>
  <span
    data-slot="cover-art"
    :data-treatment="treatment._tag"
    :data-frame="frame"
    :class="[
      'relative block size-full overflow-hidden bg-skeleton after:pointer-events-none after:absolute after:inset-0 after:rounded-[inherit] after:border-[0.5px] after:border-foreground/10',
      radius[frame],
    ]"
  >
    <template v-if="treatment._tag === 'well'">
      <CoverWell :seed="host" />
    </template>
    <MediaFit
      v-else-if="treatment._tag === 'fill'"
      :src="src"
      :aspect="aspect"
      @load="measured = $event"
      @error="failed = true"
    />
    <span
      v-else-if="treatment._tag === 'fit'"
      data-slot="cover-card"
      class="absolute inset-0 block bg-well"
      :style="surface"
    >
      <img
        :src="src!"
        alt=""
        loading="lazy"
        decoding="async"
        referrerpolicy="no-referrer"
        class="absolute size-auto max-h-full max-w-full object-contain image-in"
        :style="insetStyle"
        @load="onLoad"
        @error="failed = true"
      />
    </span>
    <span
      v-else-if="treatment._tag === 'centred'"
      data-slot="cover-logo"
      class="absolute inset-0 flex items-center justify-center bg-well"
      :style="surface"
    >
      <img
        :src="src!"
        alt=""
        loading="lazy"
        decoding="async"
        referrerpolicy="no-referrer"
        class="object-contain image-in"
        :style="shareStyle"
        @load="onLoad"
        @error="failed = true"
      />
    </span>
    <span
      v-else
      data-slot="cover-site-icon"
      class="absolute inset-0 flex items-center justify-center bg-well"
      :style="surface"
    >
      <img
        v-if="icon !== null"
        :src="icon"
        alt=""
        loading="lazy"
        decoding="async"
        referrerpolicy="no-referrer"
        class="rounded-[22%] object-contain image-in"
        :style="iconStyle"
        @load="onIconLoad"
        @error="nextIcon"
      />
      <CoverWell v-else :seed="host" />
    </span>
  </span>
</template>
