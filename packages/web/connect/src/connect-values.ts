const shellQuote = (value: string): string => `'${value.replace(/'/g, `'\\''`)}'`;

export const shortcutUrl = (origin: string, deviceId: string): string =>
  `${origin}/save?device=${encodeURIComponent(deviceId)}&url=`;

export const bookmarklet = (origin: string): string =>
  `javascript:(()=>{location.href=${JSON.stringify(`${origin}/save?title=`)}` +
  `+encodeURIComponent(document.title)+'&url='+encodeURIComponent(location.href)})()`;

export const saveLinkEndpoint = (origin: string): string => `${origin}/api/links`;

export const bearer = (token: string): string => `Bearer ${token}`;

export const extensionDownload = (origin: string): string =>
  `${origin}/downloads/stash-extension.xpi`;

export const macInstallCommand = (origin: string, token: string): string =>
  `curl -fsSL ${shellQuote(`${origin}/downloads/install-mac-agent.sh`)} | ` +
  `STASH_URL=${shellQuote(origin)} STASH_DEVICE_TOKEN=${shellQuote(token)} bash`;

export const macInstallCommandPrompt = (origin: string): string =>
  `curl -fsSL ${shellQuote(`${origin}/downloads/install-mac-agent.sh`)} | ` +
  `STASH_URL=${shellQuote(origin)} bash`;

export const macUninstallCommand = (origin: string): string =>
  `curl -fsSL ${shellQuote(`${origin}/downloads/install-mac-agent.sh`)} | bash -s -- --uninstall`;
