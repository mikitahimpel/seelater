import { defineConfig } from "vite";
import { landingLanguages } from "./scripts/landing-languages.ts";

// The landing is one HTML page, its stylesheet and a few small modules. Fonts are bundled from
// @fontsource (imported by `src/landing.css`), so the page loads nothing from another origin. The
// build writes the page once per language in `messages/`.
export default defineConfig({
  server: { port: 5174 },
  preview: { port: 4174 },
  build: {
    // Small files (the favicon) stay files instead of data: URLs inside the CSS.
    assetsInlineLimit: 0,
  },
  plugins: [landingLanguages(new URL("messages", import.meta.url).pathname)],
});
