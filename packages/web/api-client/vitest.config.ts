import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    test: {
      name: "web-api-client",
      include: ["test/**/*.test.ts"],
      env: { VITE_API_BASE_URL: "https://api.example.com" },
    },
  }),
);
