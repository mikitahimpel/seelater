import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import type { RouteRecordRaw } from "vue-router";

const page = () => import("./open-tabs-page.vue");

export const routes: ReadonlyArray<RouteRecordRaw> = [
  { path: "/open-now", name: "open-tabs", component: page },
];

export const preload = (): void => void page();

export const prefetch = (registry: AtomRegistry.AtomRegistry): void => {
  preload();
  void import("./open-tabs-prefetch.ts").then((module) => module.run(registry));
};
