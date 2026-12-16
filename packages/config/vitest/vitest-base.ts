import { defineProject } from "vitest/config";

export const base = defineProject({
  test: {
    maxWorkers: 2,
  },
});
