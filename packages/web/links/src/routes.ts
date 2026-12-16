import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import type { RouteRecordRaw } from "vue-router";

const listPage = () => import("./list/links-list-page.vue");

export const routes: ReadonlyArray<RouteRecordRaw> = [
  { path: "/links", name: "links", component: listPage },
  { path: "/save", name: "save", component: () => import("./save/save-page.vue") },
  {
    path: "/links/:id",
    name: "link-details",
    component: () => import("./details/link-details-page.vue"),
  },
];

export const preload = (): void => void listPage();

export const prefetch = (registry: AtomRegistry.AtomRegistry): void => {
  preload();
  void import("./links-prefetch.ts").then((module) => module.run(registry));
};
