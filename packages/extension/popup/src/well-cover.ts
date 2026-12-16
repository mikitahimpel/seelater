export interface WellSeed {
  readonly cx: number;
  readonly cy: number;
  readonly turn: number;
  readonly glow: number;
}

export const stepCount = 4;

const hash = (text: string): number => {
  let value = 2166136261;
  for (const char of text) value = Math.imul(value ^ char.charCodeAt(0), 16777619);
  return value >>> 0;
};

export const seed = (host: string): WellSeed => {
  const bits = hash(host);
  return {
    cx: 30 + (bits % 40),
    cy: 30 + ((bits >>> 6) % 40),
    turn: ((bits >>> 12) % 5) * 6 - 12,
    glow: 0.35 + ((bits >>> 18) % 40) / 100,
  };
};
