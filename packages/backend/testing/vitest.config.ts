import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    test: {
      name: "backend-testing",
      include: ["test/**/*.test.ts"],
      passWithNoTests: true,
    },
  }),
);
