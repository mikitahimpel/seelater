import vue from "@vitejs/plugin-vue";
import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    plugins: [vue()],
    resolve: { alias: { vue: "vue/dist/vue.esm-bundler.js" } },
    test: {
      name: "web-ui",
      include: ["test/**/*.test.ts"],
      environment: "happy-dom",
    },
  }),
);
