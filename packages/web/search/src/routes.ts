import type { RouteRecordRaw } from "vue-router";

export const routes: ReadonlyArray<RouteRecordRaw> = [
  {
    path: "/search",
    name: "search",
    redirect: (to) => ({ name: "links", query: to.query }),
  },
];
