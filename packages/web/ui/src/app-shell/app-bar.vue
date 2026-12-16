<script setup lang="ts"></script>

<template>
  <header
    data-slot="app-bar"
    class="sticky top-0 z-10 border-b border-hairline bg-background pt-[env(safe-area-inset-top)]"
  >
    <div
      data-slot="app-bar-inner"
      class="mx-auto grid max-w-[960px] grid-cols-[minmax(0,1fr)_auto] grid-rows-[3.5rem_auto] items-center justify-items-start px-4 sm:flex sm:h-14 sm:gap-8 sm:px-6"
    >
      <slot />
    </div>
  </header>
</template>
