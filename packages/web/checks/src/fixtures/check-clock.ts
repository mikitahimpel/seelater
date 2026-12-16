import type { Browser, BrowserContext, BrowserContextOptions } from "playwright";

export const start = Date.UTC(2026, 5, 17, 12, 0, 0);

export const timezoneId = "UTC";

const startedAt = performance.now();

export const now = (): number => start + Math.round(performance.now() - startedAt);

export const newContext = async (
  browser: Browser,
  options: BrowserContextOptions = {},
): Promise<BrowserContext> => {
  const context = await browser.newContext({ ...options, timezoneId });
  await context.clock.setSystemTime(now());
  return context;
};
