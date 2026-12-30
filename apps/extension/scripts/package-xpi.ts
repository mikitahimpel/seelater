import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import * as Fs from "node:fs";
import * as Path from "node:path";
import * as XpiInfo from "@seelater/ext-build/xpi-info";
import * as XpiVersion from "@seelater/ext-build/xpi-version";

const appDir = Path.resolve(import.meta.dirname, "..");
const outputDir = Path.join(appDir, ".output");
const buildDir = Path.join(outputDir, "firefox-mv2");
const signedDir = Path.join(outputDir, "signed");

const out = process.argv.slice(2).find((arg) => arg !== "--");
if (out === undefined) {
  console.error("usage: package-xpi <out.xpi>");
  process.exit(2);
}
const target = Path.resolve(process.cwd(), out);

const run = (command: string, args: ReadonlyArray<string>) => {
  const result = spawnSync(command, args, { cwd: appDir, stdio: "inherit" });
  if (result.status !== 0) {
    console.error(`package-xpi: ${command} ${args[0] ?? ""} failed`);
    process.exit(result.status ?? 1);
  }
};

const bin = (name: string) => Path.join(appDir, "node_modules", ".bin", name);

const hashDir = (dir: string): string => {
  const hash = createHash("sha256");
  const walk = (current: string) => {
    for (const entry of Fs.readdirSync(current, { withFileTypes: true }).sort((a, b) =>
      a.name.localeCompare(b.name),
    )) {
      const path = Path.join(current, entry.name);
      if (entry.isDirectory()) walk(path);
      else hash.update(Path.relative(dir, path)).update("\0").update(Fs.readFileSync(path));
    }
  };
  walk(dir);
  return hash.digest("hex").slice(0, 16);
};

const copyTo = (source: string, signed: boolean) => {
  Fs.mkdirSync(Path.dirname(target), { recursive: true });
  Fs.copyFileSync(source, target);
  Fs.writeFileSync(XpiInfo.infoPath(target), XpiInfo.infoJson(signed));
};

run(bin("wxt"), ["zip", "--browser", "firefox"]);
const key = hashDir(buildDir);
const cached = Path.join(signedDir, `${key}.xpi`);
// A value copied into the vault can keep a trailing newline, and AMO rejects such an issuer
// (401). web-ext reads both from the environment it inherits, so trim them there.
const signingKeys = ["WEB_EXT_API_KEY", "WEB_EXT_API_SECRET"] as const;
for (const name of signingKeys) {
  const value = process.env[name];
  if (value !== undefined) process.env[name] = value.trim();
}
const signing = signingKeys.every((name) => (process.env[name] ?? "") !== "");

if (Fs.existsSync(cached)) {
  copyTo(cached, true);
  console.log(`package-xpi: signed (cached ${key}) -> ${target}`);
} else if (signing) {
  const staging = Path.join(outputDir, "sign-staging");
  const artifacts = Path.join(outputDir, "sign-artifacts");
  Fs.rmSync(staging, { recursive: true, force: true });
  Fs.rmSync(artifacts, { recursive: true, force: true });
  Fs.cpSync(buildDir, staging, { recursive: true });
  const manifest = Path.join(staging, "manifest.json");
  const version = XpiVersion.signedVersion(new Date());
  Fs.writeFileSync(manifest, XpiVersion.withVersion(Fs.readFileSync(manifest, "utf8"), version));
  run(bin("web-ext"), [
    "sign",
    "--channel",
    "unlisted",
    "--source-dir",
    staging,
    "--artifacts-dir",
    artifacts,
  ]);
  const signed = Fs.readdirSync(artifacts).find((name) => name.endsWith(".xpi"));
  if (signed === undefined) {
    console.error("package-xpi: web-ext sign produced no .xpi");
    process.exit(1);
  }
  Fs.mkdirSync(signedDir, { recursive: true });
  Fs.copyFileSync(Path.join(artifacts, signed), cached);
  copyTo(cached, true);
  console.log(`package-xpi: signed ${version} -> ${target}`);
} else {
  const zip = Fs.readdirSync(outputDir).find((name) => /^seelater-.*-firefox\.zip$/.test(name));
  if (zip === undefined) {
    console.error("package-xpi: wxt zip produced no zip");
    process.exit(1);
  }
  copyTo(Path.join(outputDir, zip), false);
  console.warn(
    "package-xpi: UNSIGNED (no WEB_EXT_API_KEY / WEB_EXT_API_SECRET). Release Firefox and Zen " +
      `refuse it; see apps/extension/README.md. -> ${target}`,
  );
}
