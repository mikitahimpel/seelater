const suffixLabels = new Set(["co", "com", "org", "net", "ac", "gov", "edu"]);

const hostOf = (url: string): string => {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "";
  }
};

const plain = (text: string): string => text.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");

const ip = /^(?:\d{1,3}(?:\.\d{1,3}){3}|\[.*\])$/;

const names = (host: string): ReadonlySet<string> => {
  if (ip.test(host)) return new Set();
  const labels = host.split(".").filter((label) => label !== "");
  if (labels.length < 2) return new Set();
  const last = labels.at(-1)!;
  const suffix = labels.length > 2 && last.length === 2 && suffixLabels.has(labels.at(-2)!) ? 2 : 1;
  const site = labels.slice(0, -suffix).at(-1)!;
  return new Set([site, labels.slice(-suffix - 1).join("."), host].map(plain));
};

const leading = /^(.+?)\s+[-–—|·•]\s+(.+)$/su;
const trailing = /^(.+)\s+[-–—|·•]\s+(.+?)$/su;

export const strip = (title: string, url: string): string => {
  const site = names(hostOf(url));
  if (site.size === 0) return title;
  let rest = title.trim();
  const head = leading.exec(rest);
  if (head !== null && site.has(plain(head[1]!))) rest = head[2]!.trim();
  const tail = trailing.exec(rest);
  if (tail !== null && site.has(plain(tail[2]!))) rest = tail[1]!.trim();
  return rest === "" ? title : rest;
};
