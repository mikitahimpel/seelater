import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    maxWorkers: 2,
    projects: ["apps/*/vitest.config.ts", "packages/*/*/vitest.config.ts"],
  },
});
