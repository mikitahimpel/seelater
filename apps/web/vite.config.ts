import { existsSync } from "node:fs";
import { join, relative } from "node:path";
import tailwindcss from "@tailwindcss/vite";
import vue from "@vitejs/plugin-vue";
import { defineConfig, type Plugin } from "vite";

const checkManifest = (): Plugin => {
  let outDir = "dist";
  return {
    name: "seelater:check-manifest",
    apply: "build",
    configResolved: (config) => {
      outDir = config.build.outDir;
    },
    closeBundle() {
      const file = join(outDir, "manifest.webmanifest");
      if (!existsSync(file)) this.error(`PWA manifest missing from the build: ${file}`);
      this.environment.logger.info(`PWA manifest: ${relative(process.cwd(), file)}`);
    },
  };
};

const allowedHosts = (process.env["SEELATER_DEV_ALLOWED_HOSTS"] ?? "")
  .split(",")
  .map((host) => host.trim())
  .filter((host) => host.length > 0);
const hostsConfig = allowedHosts.length > 0 ? { allowedHosts } : {};

const apiProxy = {
  "^/api(?:[/?]|$)": {
    target: process.env["SEELATER_DEV_API_URL"] || "http://localhost:8787",
    changeOrigin: true,
    ws: true,
    rewrite: (path: string) => {
      const rest = path.slice("/api".length);
      return rest.startsWith("/") ? rest : `/${rest}`;
    },
  },
};

export default defineConfig({
  plugins: [vue(), tailwindcss(), checkManifest()],
  server: { port: 5173, proxy: apiProxy, ...hostsConfig },
  preview: { proxy: apiProxy, ...hostsConfig },
});
