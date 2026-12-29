// Writes tokens.css from src/design-tokens.ts and formats it with oxfmt.
// Usage: node scripts/write-css.ts
import { spawnSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import * as TokensCss from "../src/tokens-css.ts";

const target = fileURLToPath(new URL("../tokens.css", import.meta.url));
writeFileSync(target, TokensCss.render());
const formatted = spawnSync("pnpm", ["exec", "oxfmt", target], { stdio: "inherit" });
if (formatted.status !== 0) process.exitCode = 1;
console.log(target);
