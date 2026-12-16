import * as Live from "@seelater/ext-platform/live";
import * as PopupActions from "@seelater/ext-popup/popup-actions";
import PopupPage from "@seelater/ext-popup/popup-page";
import * as ManagedRuntime from "effect/ManagedRuntime";
import { createApp } from "vue";

createApp(PopupPage, { actions: PopupActions.make(ManagedRuntime.make(Live.layer)) }).mount("#app");
