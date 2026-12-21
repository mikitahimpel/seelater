<script setup lang="ts">
import CoverArt from "../cover/cover-art.vue";
import SectionHeader from "../section-header/section-header.vue";

defineProps<{ preview: string }>();

const logoPicture = `data:image/svg+xml,${encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><rect x="24" y="24" width="80" height="80" rx="20" fill="#c2570c"/></svg>',
)}`;
const cardPicture = `data:image/svg+xml,${encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 168"><rect width="320" height="168" fill="#f1ede6"/><rect x="24" y="30" width="190" height="14" fill="#2b2a27"/><rect x="24" y="58" width="140" height="14" fill="#2b2a27"/></svg>',
)}`;
</script>

<template>
  <section class="flex flex-col gap-3" data-slot="gallery-covers">
    <SectionHeader title="Covers" />
    <div class="grid grid-cols-3 gap-4 sm:grid-cols-6">
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt
            :src="preview"
            url="https://example.com/"
            kind="photo"
            :width="1600"
            :height="900"
            frame="thumbnail"
          />
        </div>
        <span class="text-meta text-muted-foreground">photo</span>
      </div>
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt
            :src="cardPicture"
            url="https://example.com/"
            kind="card"
            :width="320"
            :height="168"
            edge-color="#f1ede6"
            frame="thumbnail"
          />
        </div>
        <span class="text-meta text-muted-foreground">card</span>
      </div>
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt
            :src="logoPicture"
            url="https://example.com/"
            kind="logo"
            :width="512"
            :height="512"
            edge-color="#ffffff"
            frame="thumbnail"
          />
        </div>
        <span class="text-meta text-muted-foreground">logo</span>
      </div>
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt
            :src="preview"
            url="https://example.com/"
            kind="photo"
            :width="120"
            :height="68"
            frame="thumbnail"
          />
        </div>
        <span class="text-meta text-muted-foreground">too small</span>
      </div>
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt
            :src="preview"
            url="https://example.com/"
            kind="photo"
            :width="1800"
            :height="400"
            frame="thumbnail"
          />
        </div>
        <span class="text-meta text-muted-foreground">too wide</span>
      </div>
      <div class="flex flex-col gap-2">
        <div class="aspect-square w-full">
          <CoverArt url="https://example.com/" frame="thumbnail" />
        </div>
        <span class="text-meta text-muted-foreground">none</span>
      </div>
    </div>
    <div class="grid grid-cols-2 gap-4 sm:grid-cols-4">
      <div class="aspect-[4/3] w-full">
        <CoverArt url="https://example.com/" frame="card" />
      </div>
      <div class="aspect-[4/3] w-full">
        <CoverArt url="https://example.org/" frame="card" />
      </div>
      <div class="aspect-[4/3] w-full">
        <CoverArt url="https://example.net/" frame="card" />
      </div>
      <div class="aspect-[4/3] w-full">
        <CoverArt url="https://news.example.com/" frame="card" />
      </div>
    </div>
    <div class="grid gap-4 sm:grid-cols-3">
      <div class="aspect-[2/1] w-full">
        <CoverArt
          :src="cardPicture"
          url="https://example.com/"
          kind="card"
          :width="320"
          :height="168"
          edge-color="#f1ede6"
          frame="card"
        />
      </div>
      <div class="aspect-[2/1] w-full">
        <CoverArt
          :src="logoPicture"
          url="https://example.com/"
          kind="logo"
          :width="512"
          :height="512"
          edge-color="#ffffff"
          frame="card"
        />
      </div>
      <div class="aspect-[2/1] w-full">
        <CoverArt url="https://example.com/" frame="card" />
      </div>
    </div>
  </section>
</template>
