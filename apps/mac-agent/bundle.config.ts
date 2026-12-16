import { defineConfig } from "vite";

export default defineConfig({
  logLevel: "warn",
  build: {
    ssr: "src/main.ts",
    target: "node24",
    outDir: "dist",
    emptyOutDir: true,
    minify: false,
    rollupOptions: {
      output: { entryFileNames: "stash-mac-agent.mjs", codeSplitting: false },
    },
  },
  ssr: { target: "node", noExternal: true },
});
