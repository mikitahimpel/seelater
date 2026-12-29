const app: ReadonlyArray<string> = [
  "**/*",
  "../../packages/web/*/src/**",
  "../../packages/config/design-tokens/tokens.css",
];

const downloads: ReadonlyArray<string> = [
  "../extension/entrypoints/**",
  "../extension/public/**",
  "../extension/assets/**",
  "../extension/scripts/**",
  "../extension/*.{ts,json}",
  "../../packages/extension/*/src/**",
  "../mac-agent/src/**",
  "../mac-agent/launchd/**",
  "../mac-agent/*.{ts,json,sh}",
  "../../packages/mac-agent/*/src/**",
  "../../packages/contracts/*/src/**",
];

export const include = (dev: boolean): Array<string> => (dev ? [...app] : [...app, ...downloads]);
