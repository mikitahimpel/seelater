import { createApp } from "vue";
import PopupPage from "@seelater/ext-popup/popup-page";
import * as PreviewStates from "./preview-states.ts";

const wanted = location.hash.slice(1);
const state = PreviewStates.states.find((it) => it === wanted) ?? "paired";

createApp(PopupPage, { actions: PreviewStates.actions(state) }).mount("#app");
