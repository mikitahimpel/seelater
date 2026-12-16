import { execFileSync } from "node:child_process";
import * as Fs from "node:fs";
import * as Path from "node:path";
import * as AppTests from "./app-tests.ts";

const repoRoot = Path.resolve(import.meta.dirname, "../../../..");
const appsDir = Path.join(repoRoot, "apps");

const listAppsFiles = (): ReadonlyArray<string> =>
  execFileSync("git", ["ls-files", "--cached", "--others", "--exclude-standard", "--", "apps"], {
    cwd: repoRoot,
    encoding: "utf8",
  })
    .split("\n")
    .filter((path) => path !== "" && Fs.existsSync(Path.join(repoRoot, path)));

const toAppFile = (repoRelative: string): AppTests.AppFile | undefined => {
  const [, app, ...rest] = repoRelative.split("/");
  const path = rest.join("/");
  if (app === undefined || path === "" || !AppTests.isChecked(path)) return undefined;
  return { app, path, source: Fs.readFileSync(Path.join(repoRoot, repoRelative), "utf8") };
};

const readRepo = (): AppTests.Repo => ({
  files: listAppsFiles()
    .map(toAppFile)
    .filter((file): file is AppTests.AppFile => file !== undefined),
  exists: (app, path) => Fs.existsSync(Path.join(appsDir, app, path)),
});

const report = (violations: ReadonlyArray<AppTests.Violation>): void => {
  for (const violation of violations) console.error(`${violation.file}: ${violation.message}`);
  console.error(
    `\n${violations.length} problem(s) with tests in apps/. Apps are entry points; their only ` +
      `tests are smoke and end-to-end checks of the whole app.`,
  );
};

const violations = AppTests.check(readRepo());
if (violations.length > 0) {
  report(violations);
  process.exitCode = 1;
}
