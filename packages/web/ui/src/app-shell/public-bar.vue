<script setup lang="ts"></script>

<!-- The header row of a page without the app header (sign-in, invite): its controls sit where the
     app header's trailing controls do, over the page, without moving it. -->
<template>
  <div
    data-slot="public-bar"
    class="pointer-events-none fixed inset-x-0 top-0 z-10 pt-[env(safe-area-inset-top)]"
  >
    <div
      class="mx-auto flex h-14 max-w-[960px] items-center justify-end gap-3 px-4 sm:px-6 [&>*]:pointer-events-auto"
    >
      <slot />
    </div>
  </div>
</template>
