import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import type { RouteRecordRaw } from "vue-router";
import * as TodayAtoms from "./today-atoms.ts";

const todayPage = () => import("./today-page.vue");

export const routes: ReadonlyArray<RouteRecordRaw> = [
  { path: "/today", name: "today", component: todayPage },
];

export const preload = (): void => void todayPage();

export const prefetch = (registry: AtomRegistry.AtomRegistry): void => {
  preload();
  void ApiAtoms.prefetch(registry, [TodayAtoms.digest]);
};
