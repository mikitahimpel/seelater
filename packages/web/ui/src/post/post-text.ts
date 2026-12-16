export interface TextEntity {
  readonly start: number;
  readonly end: number;
  readonly url: string;
}

export interface TextPart {
  readonly text: string;
  readonly url?: string;
}

export const parts = (
  text: string,
  entities: ReadonlyArray<TextEntity>,
): ReadonlyArray<TextPart> => {
  const result: Array<TextPart> = [];
  let at = 0;
  for (const entity of [...entities].sort((a, b) => a.start - b.start)) {
    if (entity.start < at || entity.end <= entity.start || entity.end > text.length) continue;
    if (entity.start > at) result.push({ text: text.slice(at, entity.start) });
    result.push({ text: text.slice(entity.start, entity.end), url: entity.url });
    at = entity.end;
  }
  if (at < text.length) result.push({ text: text.slice(at) });
  return result;
};
