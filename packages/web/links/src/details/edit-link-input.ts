import * as Link from "@seelater/contracts-domain/link";
import * as Tag from "@seelater/contracts-domain/tag";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

const decodeTag = Schema.decodeUnknownOption(Tag.TagName);
const decodeTitle = Schema.decodeUnknownOption(Link.LinkTitle);

const separators = /[,\n]+/;

export interface EditedLink {
  readonly title: string | undefined;
  readonly tags: ReadonlyArray<Tag.TagName>;
  readonly rejected: ReadonlyArray<string>;
}

export const tagsText = (link: Link.Link): string => link.tags.join(", ");

export const parse = (title: string, tagsInput: string): EditedLink => {
  const rejected: Array<string> = [];
  const tags: Array<Tag.TagName> = [];
  for (const piece of tagsInput.split(separators)) {
    const name = piece.trim().replace(/^#+/, "").trim();
    if (name === "") continue;
    const decoded = decodeTag(name);
    if (Option.isNone(decoded)) {
      rejected.push(name);
    } else if (!tags.includes(decoded.value)) {
      tags.push(decoded.value);
    }
  }
  const trimmed = title.trim();
  const edited = Option.isSome(decodeTitle(trimmed)) ? trimmed : undefined;
  return { title: edited, tags, rejected };
};

export const changed = (link: Link.Link, edited: EditedLink): boolean =>
  (edited.title !== undefined && edited.title !== link.title) ||
  edited.tags.length !== link.tags.length ||
  edited.tags.some((tag, index) => tag !== link.tags[index]);
