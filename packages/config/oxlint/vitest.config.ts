import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    test: {
      name: "config-oxlint",
      include: ["test/**/*.test.ts"],
      testTimeout: 30_000,
    },
  }),
);
