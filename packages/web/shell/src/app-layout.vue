<script setup lang="ts">
import * as Auth from "@seelater/web-auth/routes";
import AppFrame from "@seelater/web-ui/app-frame";
import AppMain from "@seelater/web-ui/app-main";
import { RouterView, useRoute } from "vue-router";
import AppHeader from "./app-header.vue";

const route = useRoute();
</script>

<template>
  <RouterView v-if="Auth.isPublic(route)" />
  <AppFrame v-else>
    <AppHeader />
    <AppMain>
      <RouterView />
    </AppMain>
  </AppFrame>
</template>
