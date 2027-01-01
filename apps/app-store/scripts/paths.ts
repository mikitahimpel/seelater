// Where the tool keeps its files, relative to this app.
import { join, resolve } from "node:path";

export const app = resolve(import.meta.dirname, "..");
// Raw Simulator captures and the downloaded bezel stay out of git.
export const cache = join(app, ".cache");
export const captures = join(cache, "captures");
export const bezel = join(cache, "bezel");
export const messages = join(app, "messages");
// The store's pictures: screenshots/<language>/<display>/<nn>-<screen>.png.
export const screenshots = join(app, "screenshots");
// The repository: the app icon and the web app's screenshots are read from it.
export const repo = resolve(app, "..", "..");
