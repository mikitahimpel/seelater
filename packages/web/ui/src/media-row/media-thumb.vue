<script setup lang="ts">
import { Play } from "@lucide/vue";
import { computed } from "vue";
import Avatar from "../avatar/avatar.vue";
import CoverArt from "../cover/cover-art.vue";
import * as CoverLayout from "../cover/cover-layout";
import * as SiteCover from "./site-cover";

export interface ThumbCover {
  readonly kind: CoverLayout.CoverKind;
  readonly width: number | null;
  readonly height: number | null;
  readonly edgeColor: string | null;
}

const props = withDefaults(
  defineProps<{
    src?: string | null | undefined;
    aspect?: number | null | undefined;
    url?: string | undefined;
    cover?: ThumbCover | null | undefined;
    video?: boolean;
    avatar?: { readonly src: string | null; readonly name: string } | undefined;
  }>(),
  {
    src: undefined,
    aspect: undefined,
    url: undefined,
    cover: undefined,
    video: false,
    avatar: undefined,
  },
);

const hasSrc = computed(() => typeof props.src === "string" && props.src !== "");
const repoAvatar = computed(() => {
  if (props.url === undefined) return undefined;
  const src = CoverLayout.githubAvatar(props.url);
  return src === null ? undefined : { src, name: SiteCover.host(props.url) };
});
const owner = computed(() =>
  props.avatar === undefined ? repoAvatar.value : hasSrc.value ? undefined : props.avatar,
);
</script>

<template>
  <span
    data-slot="media-thumb"
    :data-empty="hasSrc ? undefined : ''"
    class="relative block h-[62px] w-[110px] sm:h-[90px] sm:w-[160px]"
  >
    <span
      v-if="owner !== undefined"
      data-slot="media-cover-avatar"
      class="relative flex size-full items-center justify-center overflow-hidden rounded-[14px] bg-well after:pointer-events-none after:absolute after:inset-0 after:rounded-[inherit] after:border-[0.5px] after:border-foreground/10 sm:rounded-[20px]"
    >
      <Avatar :src="owner.src" :name="owner.name" size="lg" />
    </span>
    <CoverArt
      v-else
      :src="src"
      :url="url"
      :aspect="aspect"
      :kind="cover?.kind"
      :width="cover?.width"
      :height="cover?.height"
      :edge-color="cover?.edgeColor"
      frame="thumbnail"
    />
    <span
      v-if="props.video"
      data-slot="media-thumb-video"
      aria-hidden="true"
      class="absolute bottom-1 left-1 flex size-4 items-center justify-center rounded-sm bg-black/70 text-white sm:size-5"
    >
      <Play class="size-2.5 fill-current" />
    </span>
  </span>
</template>
