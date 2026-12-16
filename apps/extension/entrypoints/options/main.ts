import * as BuildOrigin from "@seelater/ext-build/build-origin";
import * as OptionsActions from "@seelater/ext-options/options-actions";
import OptionsPage from "@seelater/ext-options/options-page";
import * as Live from "@seelater/ext-platform/live";
import * as ManagedRuntime from "effect/ManagedRuntime";
import { createApp } from "vue";

const builtInOrigin = BuildOrigin.normalize(import.meta.env.STASH_WEB_ORIGIN);

createApp(OptionsPage, {
  actions: OptionsActions.make(ManagedRuntime.make(Live.layer), builtInOrigin),
}).mount("#app");
