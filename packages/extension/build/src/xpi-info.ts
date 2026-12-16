export const infoPath = (xpi: string): string => xpi.replace(/\.xpi$/, "") + ".json";

export const infoJson = (signed: boolean): string => `${JSON.stringify({ signed })}\n`;
