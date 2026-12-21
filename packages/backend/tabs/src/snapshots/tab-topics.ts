import * as Canonicalize from "@seelater/backend-links/canonicalize-url";
import * as LinksRepo from "@seelater/backend-links/links-repo";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as Security from "@seelater/contracts-api/security";
import type * as TabsApi from "@seelater/contracts-api/tabs";
import type * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";

export const topicsFor = (
  urls: ReadonlyArray<Link.Url>,
): Effect.Effect<
  ReadonlyArray<TabsApi.TabTopicEntry>,
  D1Database.DatabaseError,
  LinksRepo.LinksRepo | Security.CurrentUser
> =>
  Effect.gen(function* () {
    if (urls.length === 0) return [];
    const canonical = new Map(urls.map((url) => [url, Canonicalize.canonicalize(url)]));
    const repo = yield* LinksRepo.LinksRepo;
    const links = yield* repo.findByCanonicalUrls([...new Set(canonical.values())]);
    const topicByCanonical = new Map(
      links.flatMap((link) => {
        const topic = link.tags[0];
        return topic === undefined ? [] : [[link.canonicalUrl, topic] as const];
      }),
    );
    return [...canonical].flatMap(([url, key]) => {
      const topic = topicByCanonical.get(key);
      return topic === undefined ? [] : [{ url, topic }];
    });
  }).pipe(Effect.withSpan("topicsFor"));
