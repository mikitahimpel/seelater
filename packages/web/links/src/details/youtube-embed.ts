const hosts = new Set([
  "youtube.com",
  "m.youtube.com",
  "music.youtube.com",
  "youtube-nocookie.com",
]);

const videoId = /^[\w-]{11}$/;

export const id = (url: string): string | undefined => {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return undefined;
  }
  if (parsed.protocol !== "https:" && parsed.protocol !== "http:") return undefined;
  const host = parsed.hostname.replace(/^www\./, "");
  const [first, second] = parsed.pathname.split("/").filter((part) => part !== "");
  const found =
    host === "youtu.be"
      ? first
      : !hosts.has(host)
        ? undefined
        : first === "watch"
          ? (parsed.searchParams.get("v") ?? undefined)
          : first === "shorts" || first === "live" || first === "embed"
            ? second
            : undefined;
  return found !== undefined && videoId.test(found) ? found : undefined;
};

export const aspect = (url: string): number | undefined => {
  if (id(url) === undefined) return undefined;
  const [first] = new URL(url).pathname.split("/").filter((part) => part !== "");
  return first === "shorts" ? 9 / 16 : undefined;
};

export const player = (url: string): string | undefined => {
  const video = id(url);
  return video === undefined
    ? undefined
    : `https://www.youtube-nocookie.com/embed/${video}?autoplay=1`;
};

export const thumbnail = (url: string): string | undefined => {
  const video = id(url);
  return video === undefined ? undefined : `https://i.ytimg.com/vi/${video}/hqdefault.jpg`;
};
