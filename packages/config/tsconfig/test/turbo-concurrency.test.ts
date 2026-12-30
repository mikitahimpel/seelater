import { execFileSync } from "node:child_process";
import {
  cpSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { afterAll, describe, expect, it } from "vitest";

const repoRoot = fileURLToPath(new URL("../../../../", import.meta.url));
const turbo = join(repoRoot, "node_modules/.bin/turbo");
const packages = 8;
// Each probe sleeps 1 s and 4 run at once, so the run takes at least 2 s on top of turbo's own
// start; a loaded CI runner has gone past vitest's default 5 s.
const runTimeoutMs = 30_000;

const root = mkdtempSync(join(tmpdir(), "seelater-turbo-concurrency-"));
const write = (path: string, content: unknown): void =>
  writeFileSync(join(root, path), typeof content === "string" ? content : JSON.stringify(content));

cpSync(join(repoRoot, "turbo.json"), join(root, "turbo.json"));
const rootManifest = JSON.parse(readFileSync(join(repoRoot, "package.json"), "utf8")) as {
  scripts: Record<string, string>;
};
write("package.json", {
  ...rootManifest,
  scripts: { ...rootManifest.scripts, "check:app-tests": "node --eval ''" },
});
write("pnpm-workspace.yaml", "packages:\n  - packages/*\n");
mkdirSync(join(root, "running"));
mkdirSync(join(root, "seen"));
write(
  "probe.mjs",
  [
    'import { readdirSync, rmSync, writeFileSync } from "node:fs";',
    "const self = `../../running/${process.pid}`;",
    'writeFileSync(self, "");',
    'writeFileSync(`../../seen/${process.pid}-${readdirSync("../../running").length}`, "");',
    "await new Promise((resolve) => setTimeout(resolve, 1000));",
    "rmSync(self);",
  ].join("\n"),
);
for (let index = 0; index < packages; index++) {
  mkdirSync(join(root, `packages/p${index}`), { recursive: true });
  write(`packages/p${index}/package.json`, {
    name: `p${index}`,
    private: true,
    scripts: { test: "node ../../probe.mjs" },
  });
}

const env = Object.fromEntries(
  Object.entries(process.env).filter(([key]) => !key.startsWith("TURBO_")),
);

afterAll(() => rmSync(root, { recursive: true, force: true }));

describe("turbo concurrency", () => {
  it(
    "runs at most 4 tasks at once",
    () => {
      execFileSync(turbo, ["run", "test", "--force", "--output-logs=none"], {
        cwd: root,
        env,
        stdio: "ignore",
      });
      const seen = readdirSync(join(root, "seen")).map((name) => Number(name.split("-")[1]));
      expect(seen).toHaveLength(packages);
      expect(Math.max(...seen)).toBe(4);
    },
    runTimeoutMs,
  );
});
