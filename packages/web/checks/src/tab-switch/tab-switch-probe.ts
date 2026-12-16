export interface Switch {
  readonly layout: number | null;
  readonly painted: number | null;
  readonly skeleton: boolean;
  readonly blank: boolean;
  readonly scrollY: number;
}

interface Watch {
  click: number | undefined;
  layout: number | null;
  painted: number | null;
  skeleton: boolean;
  blank: boolean;
  scrollY: number;
  stop: () => void;
}

export const arm = (
  body: HTMLElement,
  { title, rows }: { readonly title: string; readonly rows: string },
): void => {
  const doc = body.ownerDocument;
  const view = doc.defaultView! as unknown as Window & { __tabSwitch?: Watch };
  view.__tabSwitch?.stop();
  const watch: Watch = {
    click: undefined,
    layout: null,
    painted: null,
    skeleton: false,
    blank: false,
    scrollY: 0,
    stop: () => {
      observer.disconnect();
      doc.removeEventListener("click", onClick, true);
    },
  };
  const afterPaint = (done: (millis: number) => void) =>
    view.requestAnimationFrame(() => {
      const channel = new MessageChannel();
      channel.port1.onmessage = () => done(view.performance.now() - watch.click!);
      channel.port2.postMessage(null);
    });
  const seen = { layout: false, rows: false };
  const look = () => {
    if (watch.click === undefined) return;
    if (doc.querySelector("[data-slot=skeleton]") !== null) watch.skeleton = true;
    const main = doc.querySelector("[data-slot=app-main]");
    if (main !== null && main.childElementCount === 0) watch.blank = true;
    if (
      !seen.layout &&
      [...doc.querySelectorAll("h1")].some((h1) => (h1.textContent ?? "").trim() === title)
    ) {
      seen.layout = true;
      afterPaint((millis) => (watch.layout = millis));
    }
    if (!seen.rows && doc.querySelector(rows) !== null) {
      seen.rows = true;
      afterPaint((millis) => {
        watch.painted = millis;
        watch.scrollY = view.scrollY;
      });
    }
  };
  const observer = new MutationObserver(look);
  const onClick = (event: Event) => {
    if (watch.click !== undefined) return;
    watch.click = event.timeStamp;
    view.queueMicrotask(look);
  };
  observer.observe(body, { childList: true, subtree: true, attributes: true });
  doc.addEventListener("click", onClick, true);
  view.__tabSwitch = watch;
};

export const read = (body: HTMLElement): Switch => {
  const view = body.ownerDocument.defaultView! as unknown as Window & { __tabSwitch?: Watch };
  const watch = view.__tabSwitch!;
  return {
    layout: watch.layout,
    painted: watch.painted,
    skeleton: watch.skeleton,
    blank: watch.blank,
    scrollY: watch.scrollY,
  };
};
