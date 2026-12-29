<script setup lang="ts">
import * as Auth from "@seelater/web-auth/routes";
import AppFrame from "@seelater/web-ui/app-frame";
import AppMain from "@seelater/web-ui/app-main";
import PublicBar from "@seelater/web-ui/public-bar";
import { RouterView, useRoute } from "vue-router";
import AppHeader from "./app-header.vue";
import ThemeControl from "./theme-control.vue";

const route = useRoute();
</script>

<template>
  <template v-if="Auth.isPublic(route)">
    <PublicBar><ThemeControl /></PublicBar>
    <RouterView />
  </template>
  <AppFrame v-else>
    <AppHeader />
    <AppMain>
      <RouterView />
    </AppMain>
  </AppFrame>
</template>
