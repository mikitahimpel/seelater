import * as Search from "@seelater/contracts-api/search";
import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tag from "@seelater/contracts-domain/tag";
import type * as ApiClient from "@seelater/mcp-platform/api-client";
import { Effect, Schema } from "effect";
import { Tool } from "effect/ai";
import * as LinkText from "./link-text.ts";

export const defaultLimit = 10;

export const tool = Tool.make("search_links", {
  description:
    "Search saved links by meaning and keywords. Use it to find a link the user half remembers.",
  parameters: Schema.Struct({
    query: Search.SearchQuery.fields.q.annotate({
      description: "What to look for, in any language",
    }),
    mode: Schema.optionalKey(
      Search.SearchMode.annotate({
        description: "hybrid (default) combines semantic and keyword; keyword matches exact words",
      }),
    ),
    type: Schema.optionalKey(Link.LinkType),
    status: Schema.optionalKey(Link.LinkStatusInput.annotate({ description: "new, seen or done" })),
    tag: Schema.optionalKey(Tag.TagName),
    space: Schema.optionalKey(
      Space.SpaceName.annotate({ description: "Only links in this space (see list_spaces)" }),
    ),
    limit: Schema.optionalKey(
      Schema.Int.pipe(Schema.check(Schema.isBetween({ minimum: 1, maximum: 50 }))).annotate({
        description: `Most hits to return (default ${defaultLimit})`,
      }),
    ),
  }),
  success: Search.SearchResults,
})
  .annotate(Tool.Readonly, true)
  .annotate(Tool.OpenWorld, false);

export const handle =
  (api: ApiClient.SeeLaterApiClient["Service"]) =>
  ({ query: q, limit = defaultLimit, ...filters }: typeof tool.parametersSchema.Type) =>
    api.search.search({ query: { q, ...filters } }).pipe(
      Effect.map(({ hits }) => ({ hits: hits.slice(0, limit) })),
      Effect.orDie,
    );

export const text = ({ hits }: typeof Search.SearchResults.Encoded) =>
  LinkText.list(
    `${hits.length} matching link${hits.length === 1 ? "" : "s"}, best first:`,
    hits.map((hit) => hit.link),
    "No saved links match.",
  );
