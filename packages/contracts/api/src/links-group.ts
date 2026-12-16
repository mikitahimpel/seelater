import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tag from "@seelater/contracts-domain/tag";
import { Schema, SchemaTransformation } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";
import * as Timestamp from "@seelater/contracts-domain/timestamp";

export const maxBatchSize = 500;

export const maxPageSize = 100;

export const SavedLink = Schema.Struct({
  ...Link.Link.fields,
  created: Schema.Boolean,
}).annotate({ identifier: "SavedLink" });
export type SavedLink = typeof SavedLink.Type;

export const SaveLinksBatch = Schema.Struct({
  links: Schema.Array(Link.SaveLinkInput).pipe(
    Schema.check(Schema.isBetweenLength(1, maxBatchSize)),
  ),
}).annotate({ identifier: "SaveLinksBatch" });
export type SaveLinksBatch = typeof SaveLinksBatch.Type;

export const SavedLinks = Schema.Struct({
  links: Schema.Array(Link.Link),
}).annotate({ identifier: "SavedLinks" });
export type SavedLinks = typeof SavedLinks.Type;

export const LinksSort = Schema.Literals(["recent"]).annotate({ identifier: "LinksSort" });
export type LinksSort = typeof LinksSort.Type;

export const PageSize = Schema.Int.pipe(
  Schema.check(Schema.isBetween({ minimum: 1, maximum: maxPageSize })),
);

export const LinkIds = Schema.String.pipe(
  Schema.decodeTo(
    Schema.Array(Link.LinkId).pipe(Schema.check(Schema.isBetweenLength(1, maxPageSize))),
    SchemaTransformation.transform<ReadonlyArray<string>, string>({
      decode: (text) => text.split(","),
      encode: (ids) => ids.join(","),
    }),
  ),
  Schema.annotateEncoded({ identifier: "LinkIds" }),
);

export const ListLinksQuery = Schema.Struct({
  status: Schema.optionalKey(Link.LinkStatusInput),
  type: Schema.optionalKey(Link.LinkType),
  tag: Schema.optionalKey(Tag.TagName),
  space: Schema.optionalKey(Space.SpaceName),
  seen: Schema.optionalKey(Schema.Boolean),
  done: Schema.optionalKey(Schema.Boolean),
  url: Schema.optionalKey(Link.Url),
  updatedSince: Schema.optionalKey(Timestamp.Timestamp),
  ids: Schema.optionalKey(LinkIds),
  cursor: Schema.optionalKey(Schema.String.pipe(Schema.check(Schema.isNonEmpty()))),
  limit: Schema.optionalKey(PageSize),
  sort: Schema.optionalKey(LinksSort),
}).annotate({ identifier: "ListLinksQuery" });
export type ListLinksQuery = typeof ListLinksQuery.Type;

export const LinksPage = Schema.Struct({
  items: Schema.Array(Link.Link),
  nextCursor: Schema.NullOr(Schema.String),
}).annotate({ identifier: "LinksPage" });
export type LinksPage = typeof LinksPage.Type;

const LinkIdParams = { id: Link.LinkId };

export const Spaces = Schema.Struct({
  spaces: Schema.Array(Space.SpaceSummary),
}).annotate({ identifier: "Spaces" });
export type Spaces = typeof Spaces.Type;

export class LinksGroup extends HttpApiGroup.make("links")
  .add(
    HttpApiEndpoint.post("save", "/links", {
      payload: Link.SaveLinkInput,
      success: SavedLink.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.RateLimited,
    }),
    HttpApiEndpoint.post("saveBatch", "/links/batch", {
      payload: SaveLinksBatch,
      success: SavedLinks.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.RateLimited,
    }),
    HttpApiEndpoint.get("list", "/links", {
      query: ListLinksQuery,
      success: LinksPage,
    }),
    HttpApiEndpoint.get("spaces", "/spaces", {
      success: Spaces,
    }),
    HttpApiEndpoint.get("get", "/links/:id", {
      params: LinkIdParams,
      success: Link.Link,
      error: ErrorStatuses.NotFound,
    }),
    HttpApiEndpoint.patch("update", "/links/:id", {
      params: LinkIdParams,
      payload: Link.LinkPatch,
      success: Link.Link,
      error: ErrorStatuses.NotFound,
    }),
    HttpApiEndpoint.delete("remove", "/links/:id", {
      params: LinkIdParams,
      success: HttpApiSchema.NoContent,
      error: ErrorStatuses.NotFound,
    }),
  )
  .middleware(Security.Authorization) {}
