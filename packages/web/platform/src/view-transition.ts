export interface Transition {
  readonly finish: () => void;
}

interface Startable {
  readonly startViewTransition?: (update: () => Promise<void>) => unknown;
}

const prefersReducedMotion = (): boolean =>
  typeof matchMedia === "function" && matchMedia("(prefers-reduced-motion: reduce)").matches;

export const supported = (): boolean =>
  typeof (document as Startable).startViewTransition === "function" && !prefersReducedMotion();

export const begin = (): Transition | undefined => {
  if (!supported()) return undefined;
  let release: () => void = () => undefined;
  const updated = new Promise<void>((resolve) => {
    release = resolve;
  });
  (document as Startable).startViewTransition?.(() => updated);
  return { finish: release };
};
