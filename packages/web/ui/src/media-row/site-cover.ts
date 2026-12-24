export const host = (url: string): string => {
  try {
    const parsed = new URL(url);
    return parsed.protocol === "https:" || parsed.protocol === "http:"
      ? parsed.hostname.replace(/^www\./, "")
      : "";
  } catch {
    return "";
  }
};

const origin = (url: string): string | null => {
  try {
    const { protocol, host } = new URL(url);
    return (protocol === "https:" || protocol === "http:") && host !== ""
      ? `${protocol}//${host}`
      : null;
  } catch {
    return null;
  }
};

export const favicon = (url: string): string | null => {
  const base = origin(url);
  return base === null ? null : `${base}/favicon.ico`;
};

export const siteIcons = (url: string): ReadonlyArray<string> => {
  const base = origin(url);
  return base === null ? [] : [`${base}/apple-touch-icon.png`, `${base}/favicon.ico`];
};

export const hue = (host: string): number => {
  let hash = 0x811c9dc5;
  for (let i = 0; i < host.length; i++) {
    hash ^= host.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  return hash % 360;
};
