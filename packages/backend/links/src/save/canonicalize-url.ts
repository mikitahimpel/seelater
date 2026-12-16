import * as Link from "@seelater/contracts-domain/link";
import * as Option from "effect/Option";
import * as XPostUrl from "./x-post-url.ts";

const trackingParams = new Set([
  "fbclid",
  "gclid",
  "dclid",
  "gbraid",
  "wbraid",
  "msclkid",
  "yclid",
  "twclid",
  "ttclid",
  "li_fat_id",
  "igshid",
  "mc_cid",
  "mc_eid",
  "_hsenc",
  "_hsmi",
  "_ga",
  "_gl",
  "mkt_tok",
  "oly_anon_id",
  "oly_enc_id",
  "rb_clickid",
  "vero_id",
  "wickedid",
  "ref_src",
  "ref_url",
]);

const isTrackingParam = (name: string): boolean => {
  const lower = name.toLowerCase();
  return lower.startsWith("utm_") || trackingParams.has(lower);
};

const youtubeHosts = new Set(["youtube.com", "m.youtube.com", "music.youtube.com"]);

const youtubeVideoId = (url: URL): string | undefined => {
  if (url.hostname === "youtu.be") return url.pathname.split("/")[1] || undefined;
  if (!youtubeHosts.has(url.hostname)) return undefined;
  if (url.pathname === "/watch") return url.searchParams.get("v") || undefined;
  const [, kind, id] = url.pathname.split("/");
  return kind === "shorts" || kind === "embed" || kind === "live" || kind === "v"
    ? id || undefined
    : undefined;
};

const xPostUrl = (url: URL): string | undefined =>
  Option.getOrUndefined(Option.map(XPostUrl.target(url.href), XPostUrl.canonicalUrl));

const isRouteFragment = (hash: string): boolean => hash.startsWith("#/") || hash.startsWith("#!");

export const canonicalize = (input: Link.Url): Link.Url => {
  const url = new URL(input);
  url.hostname = url.hostname
    .toLowerCase()
    .replace(/^www\./, "")
    .replace(/\.$/, "");

  const videoId = youtubeVideoId(url);
  if (videoId !== undefined) {
    return Link.Url.make(`https://youtube.com/watch?v=${encodeURIComponent(videoId)}`);
  }

  const post = xPostUrl(url);
  if (post !== undefined) return Link.Url.make(post);

  const params = [...url.searchParams].filter(([name]) => !isTrackingParam(name));
  params.sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  url.search = new URLSearchParams(params).toString();

  if (url.pathname.length > 1) url.pathname = url.pathname.replace(/\/+$/, "") || "/";
  if (!isRouteFragment(url.hash)) url.hash = "";

  return Link.Url.make(url.toString());
};
