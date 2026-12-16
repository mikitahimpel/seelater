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

export const favicon = (url: string): string | null => {
  try {
    const { protocol, host } = new URL(url);
    return (protocol === "https:" || protocol === "http:") && host !== ""
      ? `${protocol}//${host}/favicon.ico`
      : null;
  } catch {
    return null;
  }
};

export const hue = (host: string): number => {
  let hash = 0x811c9dc5;
  for (let i = 0; i < host.length; i++) {
    hash ^= host.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  return hash % 360;
};
