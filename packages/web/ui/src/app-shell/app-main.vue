<script setup lang="ts"></script>

<template>
  <main
    data-slot="app-main"
    class="mx-auto w-full max-w-[960px] flex-1 px-4 pt-6 pb-[calc(5rem+var(--action-bar-space,0px)+env(safe-area-inset-bottom))] sm:px-6 sm:pt-8 sm:pb-12"
  >
    <slot />
  </main>
</template>
