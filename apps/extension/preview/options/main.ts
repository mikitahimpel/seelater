import { createApp } from "vue";
import OptionsPage from "@seelater/ext-options/options-page";
import * as PreviewStates from "./preview-states.ts";

const wanted = location.hash.slice(1);
const state = PreviewStates.states.find((it) => it === wanted) ?? "unpaired";

createApp(OptionsPage, { actions: PreviewStates.actions(state) }).mount("#app");
