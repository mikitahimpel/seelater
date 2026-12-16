const siteNames = new Set(["youtube"]);

const edgeSeparators = /^[\s\-–—|·:•]+|[\s\-–—|·:•]+$/g;

export const isSiteNameTitle = (title: string): boolean => {
  const bare = title.replace(edgeSeparators, "");
  return bare === "" || siteNames.has(bare.toLowerCase());
};

const junkTags = new Set([
  "unclassified",
  "uncategorized",
  "unknown",
  "unknown topic",
  "unidentified topic",
  "unknown content",
  "missing title",
  "no title",
  "untitled",
  "missing content",
  "no content",
  "unavailable",
  "content unavailable",
]);

export const isJunkTag = (tag: string): boolean => junkTags.has(tag.trim().toLowerCase());
