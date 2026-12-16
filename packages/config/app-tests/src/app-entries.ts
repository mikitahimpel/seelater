export const entries: Readonly<Record<string, ReadonlyArray<string>>> = {
  api: ["src/worker.ts"],
  codegen: ["src/main.ts"],
  extension: ["entrypoints/**", "wxt.config.ts"],
  "mac-agent": ["src/main.ts"],
  mcp: ["src/worker.ts"],
  migrate: ["src/main.ts"],
  web: ["src/main.ts", "src/web-worker.ts", "vite.config.ts", "scripts/build-memo.ts"],
};

export const isEntry = (app: string, path: string): boolean =>
  (entries[app] ?? []).some((pattern) =>
    pattern.endsWith("/**") ? path.startsWith(pattern.slice(0, -2)) : path === pattern,
  );
