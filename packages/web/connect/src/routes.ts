import type { RouteRecordRaw } from "vue-router";

export const connectionsHash = "#connections";

export const settingsDevices = "settings-devices";

export const routes: ReadonlyArray<RouteRecordRaw> = [
  {
    path: "/connect",
    name: "connect",
    redirect: (to) => ({ name: settingsDevices, query: to.query }),
  },
  {
    path: "/connect/extension",
    name: "connect-extension",
    component: () => import("./pair/connect-extension-page.vue"),
    props: (route) => ({
      code: typeof route.query.code === "string" ? route.query.code : undefined,
      browser: typeof route.query.browser === "string" ? route.query.browser : undefined,
    }),
  },
];
