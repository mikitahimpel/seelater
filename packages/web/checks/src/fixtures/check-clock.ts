import type { Browser, BrowserContext, BrowserContextOptions } from "playwright";

export const start = Date.UTC(2026, 5, 17, 12, 0, 0);

export const timezoneId = "UTC";

const startedAt = performance.now();

export const now = (): number => start + Math.round(performance.now() - startedAt);

/** The browser's language for every check, `SEELATER_CHECK_LOCALE` (default the browser's own). */
export const locale: string | undefined = process.env["SEELATER_CHECK_LOCALE"] || undefined;

export const newContext = async (
  browser: Browser,
  options: BrowserContextOptions = {},
): Promise<BrowserContext> => {
  const context = await browser.newContext({
    ...options,
    timezoneId,
    ...(locale === undefined ? {} : { locale }),
  });
  await context.clock.setSystemTime(now());
  return context;
};
