import { defineConfig, type UserManifest } from "wxt";
import * as BuildOrigin from "@stash/ext-build/build-origin";

const icons = {
  16: "icon/16.png",
  32: "icon/32.png",
  48: "icon/48.png",
  96: "icon/96.png",
  128: "icon/128.png",
};

const firefoxManifest: UserManifest = {
  name: "Stash",
  description: "Save links and open tabs to Stash.",
  permissions: [
    "tabs",
    "tabGroups",
    "contextualIdentities",
    "storage",
    "alarms",
    "https://*/*",
    "http://*/*",
  ],
  browser_action: {
    default_title: "Stash",
    default_icon: { 16: "icon/16.png", 32: "icon/32.png" },
  },
  icons,
  commands: {
    _execute_browser_action: {
      suggested_key: { default: "Alt+Shift+A" },
      description: "Open the Stash popup",
    },
    "save-current-tab": {
      suggested_key: { default: "Alt+Shift+S" },
      description: "Save the current tab to Stash",
    },
    "save-all-and-close": {
      suggested_key: { default: "Alt+Shift+W" },
      description: "Save all tabs of this window or workspace to Stash and close them",
    },
  },
  browser_specific_settings: {
    gecko: {
      id: "stash@extension",
      strict_min_version: "128.0",
      data_collection_permissions: { required: ["browsingActivity"] },
    },
  },
};

const safariManifest: UserManifest = {
  name: "Stash",
  description: "Show this iPhone's Safari tabs in Stash.",
  permissions: ["tabs", "storage", "alarms", "nativeMessaging", "https://*/*", "http://*/*"],
  icons,
};

export default defineConfig({
  modules: ["@wxt-dev/module-vue"],
  imports: false,
  zip: {
    artifactTemplate: "stash-{{version}}-{{browser}}.zip",
    zipSources: false,
  },
  vite: () => ({ define: BuildOrigin.define(process.env) }),
  hooks: {
    "config:resolved": (wxt) => {
      Object.assign(wxt.config.imports, { autoImport: false });
    },
  },
  manifest: ({ browser }) => (browser === "safari" ? safariManifest : firefoxManifest),
});
