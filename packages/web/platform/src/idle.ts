export const fallbackMillis = 200;

export const whenIdle = (run: () => void, timeoutMillis = 2000): (() => void) => {
  if (typeof window.requestIdleCallback === "function") {
    const id = window.requestIdleCallback(() => run(), { timeout: timeoutMillis });
    return () => window.cancelIdleCallback(id);
  }
  const id = window.setTimeout(run, fallbackMillis);
  return () => window.clearTimeout(id);
};
