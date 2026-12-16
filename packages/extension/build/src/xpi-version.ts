export const signedVersion = (at: Date): string => {
  const day = at.getUTCFullYear() * 10_000 + (at.getUTCMonth() + 1) * 100 + at.getUTCDate();
  const minute = at.getUTCHours() * 60 + at.getUTCMinutes();
  return `1.${day}.${minute}`;
};

export const withVersion = (manifest: string, version: string): string => {
  const parsed = JSON.parse(manifest) as Record<string, unknown>;
  return `${JSON.stringify({ ...parsed, version }, null, 2)}\n`;
};
