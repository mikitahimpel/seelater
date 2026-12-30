import { defineConfig, type UserManifest } from "wxt";
import * as BuildOrigin from "@seelater/ext-build/build-origin";

const icons = {
  16: "icon/16.png",
  32: "icon/32.png",
  48: "icon/48.png",
  96: "icon/96.png",
  128: "icon/128.png",
};

const firefoxManifest: UserManifest = {
  name: "SeeLater",
  description: "Save links and open tabs to SeeLater.",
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
    default_title: "SeeLater",
    default_icon: { 16: "icon/16.png", 32: "icon/32.png" },
  },
  icons,
  commands: {
    _execute_browser_action: {
      suggested_key: { default: "Alt+Shift+A" },
      description: "Open the SeeLater popup",
    },
    "save-current-tab": {
      suggested_key: { default: "Alt+Shift+S" },
      description: "Save the current tab to SeeLater",
    },
    "save-all-and-close": {
      suggested_key: { default: "Alt+Shift+W" },
      description: "Save all tabs of this window or workspace to SeeLater and close them",
    },
  },
  browser_specific_settings: {
    gecko: {
      id: "seelater@seelater.link",
      strict_min_version: "128.0",
      data_collection_permissions: { required: ["browsingActivity"] },
    },
  },
};

const safariManifest: UserManifest = {
  name: "SeeLater",
  description: "Show this iPhone's Safari tabs in SeeLater.",
  permissions: ["tabs", "storage", "alarms", "nativeMessaging", "https://*/*", "http://*/*"],
  icons,
};

const chromeManifest = (origin: string): UserManifest => ({
  name: "SeeLater",
  description: "Save links and open tabs to SeeLater.",
  permissions: ["tabs", "tabGroups", "storage", "alarms"],
  host_permissions: origin === "" ? ["https://*/*", "http://*/*"] : [`${origin}/*`],
  action: {
    default_title: "SeeLater",
    default_icon: { 16: "icon/16.png", 32: "icon/32.png" },
  },
  icons,
  commands: {
    _execute_action: {
      suggested_key: { default: "Alt+Shift+A" },
      description: "Open the SeeLater popup",
    },
    "save-current-tab": {
      suggested_key: { default: "Alt+Shift+S" },
      description: "Save the current tab to SeeLater",
    },
    "save-all-and-close": {
      suggested_key: { default: "Alt+Shift+W" },
      description: "Save all tabs of this window to SeeLater and close them",
    },
  },
  minimum_chrome_version: "116",
});

const manifestFor = (browser: string): UserManifest => {
  if (browser === "safari") return safariManifest;
  if (browser === "chrome")
    return chromeManifest(BuildOrigin.normalize(process.env.STASH_WEB_ORIGIN));
  return firefoxManifest;
};

export default defineConfig({
  modules: ["@wxt-dev/module-vue"],
  imports: false,
  zip: {
    artifactTemplate: "seelater-{{version}}-{{browser}}.zip",
    zipSources: false,
  },
  vite: () => ({ define: BuildOrigin.define(process.env) }),
  hooks: {
    "config:resolved": (wxt) => {
      Object.assign(wxt.config.imports, { autoImport: false });
    },
  },
  manifest: ({ browser }) => manifestFor(browser),
});
