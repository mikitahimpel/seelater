<script setup lang="ts">
import * as Auth from "@seelater/web-auth/routes";
import AppFrame from "@seelater/web-ui/app-frame";
import AppMain from "@seelater/web-ui/app-main";
import PublicBar from "@seelater/web-ui/public-bar";
import { KeepAlive } from "vue";
import { RouterView, useRoute } from "vue-router";
import AppHeader from "./app-header.vue";
import ThemeControl from "./theme-control.vue";

const route = useRoute();
// The header tabs' pages stay mounted while another page shows: going back to one shows its list
// as it was, instead of building every row again (check:tab-switch).
const kept = ["links-list-page", "open-tabs-page"];
</script>

<template>
  <template v-if="Auth.isPublic(route)">
    <PublicBar><ThemeControl /></PublicBar>
    <RouterView />
  </template>
  <AppFrame v-else>
    <AppHeader />
    <AppMain>
      <RouterView v-slot="{ Component }">
        <KeepAlive :include="kept"><component :is="Component" /></KeepAlive>
      </RouterView>
    </AppMain>
  </AppFrame>
</template>
