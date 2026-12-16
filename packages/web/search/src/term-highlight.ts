export interface Part {
  readonly text: string;
  readonly match: boolean;
}

const minTermLength = 2;

const escape = (term: string): string => term.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

export const terms = (query: string): ReadonlyArray<string> => {
  const seen = new Map<string, string>();
  for (const word of query.split(/\s+/u)) {
    const key = word.toLocaleLowerCase();
    if ([...word].length >= minTermLength && !seen.has(key)) seen.set(key, word);
  }
  return [...seen.values()].toSorted((a, b) => b.length - a.length);
};

export const split = (text: string, query: string): ReadonlyArray<Part> => {
  const found = terms(query);
  if (text === "" || found.length === 0) return text === "" ? [] : [{ text, match: false }];
  const pattern = new RegExp(found.map(escape).join("|"), "giu");
  const parts: Array<Part> = [];
  let last = 0;
  for (const hit of text.matchAll(pattern)) {
    if (hit.index > last) parts.push({ text: text.slice(last, hit.index), match: false });
    parts.push({ text: hit[0], match: true });
    last = hit.index + hit[0].length;
  }
  if (last < text.length) parts.push({ text: text.slice(last), match: false });
  return parts;
};
