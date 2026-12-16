import * as Path from "node:path";
import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(
  VitestBase.base,
  defineProject({
    resolve: {
      alias: {
        "cloudflare:workers": Path.resolve(import.meta.dirname, "test/cloudflare-workers-stub.ts"),
      },
    },
    test: {
      name: "mcp-auth",
      include: ["test/**/*.test.ts"],
      server: { deps: { inline: ["@cloudflare/workers-oauth-provider"] } },
    },
  }),
);
