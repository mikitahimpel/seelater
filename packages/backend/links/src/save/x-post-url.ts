import * as Option from "effect/Option";

const hosts: ReadonlySet<string> = new Set([
  "x.com",
  "twitter.com",
  "mobile.x.com",
  "mobile.twitter.com",
  "m.twitter.com",
  "fxtwitter.com",
  "vxtwitter.com",
  "fixupx.com",
  "fixvx.com",
]);

export interface Target {
  readonly handle: string;
  readonly id: string;
}

const host = (url: string): Option.Option<URL> => {
  if (!URL.canParse(url)) return Option.none();
  const parsed = new URL(url);
  return hosts.has(parsed.hostname.toLowerCase().replace(/^www\./, ""))
    ? Option.some(parsed)
    : Option.none();
};

export const isXHost = (url: string): boolean => Option.isSome(host(url));

const statusPath = /^\/(?:([A-Za-z0-9_]{1,30})|i\/web)\/status(?:es)?\/(\d{1,25})(?:\/|$)/;

export const target = (url: string): Option.Option<Target> =>
  host(url).pipe(
    Option.flatMapNullishOr((parsed) => statusPath.exec(parsed.pathname)),
    Option.flatMap(([, handle, id]) =>
      id === undefined ? Option.none() : Option.some({ handle: handle ?? "i", id }),
    ),
  );

export const postUrl = (handle: string, id: string): string =>
  `https://x.com/${handle}/status/${id}`;

export const canonicalUrl = (target: Target): string =>
  postUrl(target.handle.toLowerCase(), target.id);
