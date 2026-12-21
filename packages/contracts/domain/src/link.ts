import { Schema, SchemaTransformation } from "effect";
import * as Device from "./device.ts";
import * as Space from "./space.ts";
import * as Tag from "./tag.ts";
import * as Timestamp from "./timestamp.ts";

export const LinkId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("LinkId"),
).annotate({ identifier: "LinkId" });
export type LinkId = typeof LinkId.Type;

export const Url = Schema.String.pipe(
  Schema.check(
    Schema.isPattern(/^https?:\/\/[^\s/?#]+[^\s]*$/i, {
      message: "Expected an absolute http(s) URL",
    }),
  ),
  Schema.brand("Url"),
).annotate({ identifier: "Url" });
export type Url = typeof Url.Type;

export const LinkStatus = Schema.Literals(["new", "seen", "done"]).annotate({
  identifier: "LinkStatus",
});
export type LinkStatus = typeof LinkStatus.Type;

export const LinkStatusInput = Schema.Literals(["new", "seen", "done", "archived"]).pipe(
  Schema.decodeTo(
    LinkStatus,
    SchemaTransformation.transform<LinkStatus, "new" | "seen" | "done" | "archived">({
      decode: (status) => (status === "archived" ? "done" : status),
      encode: (status) => status,
    }),
  ),
  Schema.annotateEncoded({ identifier: "LinkStatusInput" }),
);
export type LinkStatusInput = typeof LinkStatusInput.Encoded;

export const LinkType = Schema.Literals(["article", "video", "tool", "repo", "other"]).annotate({
  identifier: "LinkType",
});
export type LinkType = typeof LinkType.Type;

export const LinkTitle = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(1000)),
).annotate({ identifier: "LinkTitle" });

export const LinkAuthor = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(200)),
).annotate({ identifier: "LinkAuthor" });

export const PostHandle = Schema.String.pipe(
  Schema.check(Schema.isPattern(/^[A-Za-z0-9_]{1,30}$/, { message: "Expected an X handle" })),
).annotate({ identifier: "PostHandle" });

export const PostAuthor = Schema.Struct({
  name: Schema.String,
  handle: PostHandle,
  avatarUrl: Schema.NullOr(Url),
  verified: Schema.Boolean,
}).annotate({ identifier: "PostAuthor" });
export type PostAuthor = typeof PostAuthor.Type;

export const PostEntity = Schema.Struct({
  kind: Schema.Literals(["link", "mention", "hashtag", "cashtag"]),
  start: Schema.Int,
  end: Schema.Int,
  url: Url,
}).annotate({ identifier: "PostEntity" });
export type PostEntity = typeof PostEntity.Type;

export const PostPhoto = Schema.Struct({
  kind: Schema.Literal("photo"),
  url: Url,
  width: Schema.NullOr(Schema.Int),
  height: Schema.NullOr(Schema.Int),
}).annotate({ identifier: "PostPhoto" });
export type PostPhoto = typeof PostPhoto.Type;

export const PostVideo = Schema.Struct({
  kind: Schema.Literals(["video", "gif"]),
  posterUrl: Url,
  videoUrl: Schema.NullOr(Url),
  width: Schema.NullOr(Schema.Int),
  height: Schema.NullOr(Schema.Int),
  durationMs: Schema.NullOr(Schema.Int),
}).annotate({ identifier: "PostVideo" });
export type PostVideo = typeof PostVideo.Type;

export const PostMedia = Schema.Union([PostPhoto, PostVideo]).annotate({ identifier: "PostMedia" });
export type PostMedia = typeof PostMedia.Type;

export const PostCounts = Schema.Struct({
  likes: Schema.NullOr(Schema.Int),
  replies: Schema.NullOr(Schema.Int),
}).annotate({ identifier: "PostCounts" });
export type PostCounts = typeof PostCounts.Type;

const postFields = {
  id: Schema.String,
  url: Url,
  author: PostAuthor,
  text: Schema.String,
  entities: Schema.Array(PostEntity),
  createdAt: Schema.NullOr(Timestamp.Timestamp),
  media: Schema.Array(PostMedia),
  replyTo: Schema.NullOr(PostHandle),
  counts: Schema.NullOr(PostCounts),
  long: Schema.Boolean,
};

export const QuotedPost = Schema.Struct(postFields).annotate({ identifier: "QuotedPost" });
export type QuotedPost = typeof QuotedPost.Type;

export const Post = Schema.Struct({
  state: Schema.Literal("available"),
  ...postFields,
  quoted: Schema.NullOr(QuotedPost),
}).annotate({ identifier: "Post" });
export type Post = typeof Post.Type;

export const PostUnavailable = Schema.Struct({
  state: Schema.Literal("unavailable"),
  id: Schema.String,
  url: Url,
}).annotate({ identifier: "PostUnavailable" });
export type PostUnavailable = typeof PostUnavailable.Type;

export const LinkPost = Schema.Union([Post, PostUnavailable]).annotate({ identifier: "LinkPost" });
export type LinkPost = typeof LinkPost.Type;

export const CoverKind = Schema.Literals(["photo", "card", "logo"]).annotate({
  identifier: "CoverKind",
});
export type CoverKind = typeof CoverKind.Type;

export const EdgeColor = Schema.String.pipe(
  Schema.check(Schema.isPattern(/^#[0-9a-f]{6}$/i, { message: "Expected a #rrggbb colour" })),
).annotate({ identifier: "EdgeColor" });

export const Cover = Schema.Struct({
  url: Url,
  width: Schema.NullOr(Schema.Int),
  height: Schema.NullOr(Schema.Int),
  kind: CoverKind,
  edgeColor: Schema.NullOr(EdgeColor),
}).annotate({ identifier: "Cover" });
export type Cover = typeof Cover.Type;

export const Link = Schema.Struct({
  id: LinkId,
  url: Url,
  canonicalUrl: Schema.NullOr(Url),
  title: Schema.NullOr(LinkTitle),
  status: LinkStatus,
  type: Schema.NullOr(LinkType),
  summary: Schema.NullOr(Schema.String),
  language: Schema.NullOr(Schema.String),
  imageUrl: Schema.NullOr(Url),
  cover: Schema.optionalKey(Schema.NullOr(Cover)),
  author: Schema.NullOr(LinkAuthor),
  tags: Schema.Array(Tag.TagName),
  sourceDeviceId: Schema.NullOr(Device.DeviceId),
  createdAt: Timestamp.Timestamp,
  enrichedAt: Schema.NullOr(Timestamp.Timestamp),
  post: Schema.optionalKey(LinkPost),
  updatedAt: Schema.optionalKey(Timestamp.Timestamp),
  space: Schema.optionalKey(Schema.NullOr(Space.Space)),
}).annotate({ identifier: "Link" });
export type Link = typeof Link.Type;

export const SaveLinkInput = Schema.Struct({
  url: Url,
  title: Schema.optionalKey(LinkTitle),
  tags: Schema.optionalKey(Schema.Array(Tag.TagName)),
  deviceId: Schema.optionalKey(Device.DeviceId),
  space: Schema.optionalKey(Space.Space),
}).annotate({ identifier: "SaveLinkInput" });
export type SaveLinkInput = typeof SaveLinkInput.Type;

export const LinkPatch = Schema.Struct({
  title: Schema.optionalKey(LinkTitle),
  status: Schema.optionalKey(LinkStatusInput),
  type: Schema.optionalKey(LinkType),
  tags: Schema.optionalKey(Schema.Array(Tag.TagName)),
}).annotate({ identifier: "LinkPatch" });
export type LinkPatch = typeof LinkPatch.Type;
