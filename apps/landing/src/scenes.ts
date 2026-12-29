// The product moving: five small scenes that replay while they are on screen. Each scene's markup
// is a finished frame, so with no script or with reduced motion the page is complete; a scene
// only replays it. Leaving the screen aborts the scene and puts the finished frame back.

import type { Well } from "./well.ts";

type Scene = {
  readonly play: (signal: AbortSignal) => Promise<void>;
  readonly reset: () => void;
};

type SceneContext = { readonly stage: HTMLElement; readonly wells: ReadonlyMap<Element, Well> };

// A scene starts when this much of it is on screen.
const VISIBLE_RATIO = 0.3;
const EASE_OUT = "cubic-bezier(0.23, 1, 0.32, 1)";
// A falling thing speeds up: ease-in is right here, it is gravity, not an interface response.
const EASE_FALL = "cubic-bezier(0.55, 0.05, 0.9, 0.4)";
// Seconds between a new link landing in the Inbox stream.
const STREAM_INTERVAL_MS = 1700;
const INBOX_ROWS = 5;
const TAB_STAGGER_MS = 7;
const TYPE_DELAY_MS = 38;
// Scattered tabs keep this far (px) from the edge of the groups area.
const SCATTER_MARGIN = 6;

const sleep = (ms: number, signal: AbortSignal): Promise<void> =>
  new Promise((resolve, reject) => {
    const timer = setTimeout(resolve, ms);
    signal.addEventListener(
      "abort",
      () => {
        clearTimeout(timer);
        reject(new DOMException("aborted", "AbortError"));
      },
      { once: true },
    );
  });

const mulberry32 = (seed: number): (() => number) => {
  let state = seed;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
};

const must = <T extends Element>(root: ParentNode, selector: string): T => {
  const found = root.querySelector<T>(selector);
  if (found === null) throw new Error(`landing: missing ${selector}`);
  return found;
};

/** Marks the next frame so a transition starts from the state set just before it. */
const nextFrame = (): Promise<void> =>
  new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => resolve())));

// Inbox: links from every device drop into one list.

type Source = "iphone" | "mac" | "zen" | "web";
type StreamItem = {
  readonly title: string;
  readonly summary: string;
  readonly host: string;
  readonly source: Source;
  readonly cover?: string;
};

const STREAM: ReadonlyArray<StreamItem> = [
  {
    title: "Why we left the cloud",
    summary: "What a small team saved by running its own servers.",
    host: "example.org",
    source: "zen",
  },
  {
    title: "How tides really work",
    summary: "The moon explains less than you think.",
    host: "video.example.org",
    source: "iphone",
    cover: "lighthouse",
  },
  {
    title: "The case for boring tech",
    summary: "Choose the tool that will still be there next year.",
    host: "example.net",
    source: "web",
    cover: "quiet-desk",
  },
  {
    title: "Lisbon in four days",
    summary: "Trams, tiles and where to eat after nine.",
    host: "travel.example.com",
    source: "mac",
    cover: "tram",
  },
  {
    title: "A small guide to kerning",
    summary: "Spacing letters by eye, with a few rules of thumb.",
    host: "docs.example.com",
    source: "zen",
    cover: "slow-software",
  },
  {
    title: "Open source at a small scale",
    summary: "Keeping a project alive with an hour a week.",
    host: "example.org",
    source: "iphone",
  },
  {
    title: "Why sleep is a feature",
    summary: "Eight hours, treated as part of the work.",
    host: "example.com",
    source: "mac",
  },
  {
    title: "Notes from a slow week",
    summary: "What changed when the calendar was left empty.",
    host: "example.net",
    source: "web",
    cover: "notebook",
  },
];

// Words a scene writes as it plays come from the page, which the build wrote in its language:
// a template on the element, or the plural forms of a count (`data-forms`, "#" for the number).
const plurals = new Intl.PluralRules(document.documentElement.lang);

const counted = (element: HTMLElement, value: number): string => {
  const forms = JSON.parse(element.dataset["forms"] ?? "{}") as Record<string, string>;
  const form = forms[plurals.select(value)] ?? forms["other"] ?? "#";
  return form.replace("#", String(value));
};

const CHEVRON = `<svg class="chevron" viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" /></svg>`;

const coverMarkup = (picture: string | undefined): string =>
  picture === undefined
    ? `<svg class="cover" aria-hidden="true"><use href="#cover"></use></svg>`
    : `<img class="cover" src="/covers/${picture}.webp" width="56" height="56" alt="" aria-hidden="true" />`;

const inboxScene = ({ stage }: SceneContext): Scene => {
  const rows = must<HTMLOListElement>(stage, "[data-rows]");
  const count = must<HTMLElement>(stage, "[data-count]");
  const finished = rows.innerHTML;
  const finishedCount = count.textContent;
  const sideCount = must<HTMLElement>(stage, "[data-side]");
  const sources = [...stage.querySelectorAll<HTMLElement>("[data-src]")];
  let links = 11;

  const land = async (item: StreamItem, signal: AbortSignal): Promise<void> => {
    const source = sources.find((candidate) => candidate.dataset["src"] === item.source);
    source?.classList.add("on");
    await sleep(260, signal);
    const row = document.createElement("li");
    row.className = "row is-new";
    row.style.setProperty("--n", "-1");
    row.innerHTML = `${coverMarkup(item.cover)}<div><p class="row-title" lang="en"></p><p class="row-summary" lang="en"></p><p class="row-meta"></p></div>${CHEVRON}`;
    must<HTMLElement>(row, ".row-title").textContent = item.title;
    must<HTMLElement>(row, ".row-summary").textContent = item.summary;
    const justNow = rows.dataset["justNow"] ?? "{host}";
    must<HTMLElement>(row, ".row-meta").textContent = justNow.replace("{host}", item.host);
    rows.append(row);
    await nextFrame();
    for (const existing of rows.querySelectorAll<HTMLElement>(".row")) {
      const index = Number(existing.style.getPropertyValue("--n"));
      existing.style.setProperty("--n", String(index + 1));
      if (index + 1 >= INBOX_ROWS) {
        existing.classList.add("is-gone");
        setTimeout(() => existing.remove(), 500);
      }
    }
    row.classList.remove("is-new");
    links += 1;
    count.textContent = counted(count, links);
    sideCount.textContent = String(links);
    setTimeout(() => source?.classList.remove("on"), 900);
  };

  return {
    async play(signal) {
      let index = 0;
      for (;;) {
        await sleep(STREAM_INTERVAL_MS, signal);
        const item = STREAM[index % STREAM.length];
        index += 1;
        if (item !== undefined) await land(item, signal);
      }
    },
    reset() {
      rows.innerHTML = finished;
      count.textContent = finishedCount;
      sideCount.textContent = "11";
      links = 11;
      for (const source of sources) source.classList.remove("on");
    },
  };
};

// Done: a link sinks into the well and comes back out.

const doneScene = ({ stage, wells }: SceneContext): Scene => {
  const row = must<HTMLElement>(stage, "[data-done-row]");
  const button = must<HTMLButtonElement>(stage, "[data-done]");
  const count = must<HTMLElement>(stage, "[data-count]");
  const wellStage = must<HTMLElement>(stage, ".well-stage");
  const well = wells.get(wellStage);
  let busy = false;
  let animations: Array<Animation> = [];
  let links = 12;

  const setCount = (value: number): void => {
    links = value;
    count.textContent = counted(count, links);
  };

  const vectorToWell = (): { x: number; y: number } => {
    const from = row.getBoundingClientRect();
    const to = wellStage.getBoundingClientRect();
    return {
      x: to.left + to.width / 2 - (from.left + from.width / 2),
      y: to.top + to.height / 2 - (from.top + from.height / 2),
    };
  };

  const cycle = async (signal: AbortSignal): Promise<void> => {
    if (busy) return;
    busy = true;
    try {
      button.classList.add("is-pressed");
      await sleep(130, signal);
      button.classList.add("is-done");
      await sleep(260, signal);
      const { x, y } = vectorToWell();
      const sunk = `translate(${x}px, ${y}px) scale(0.08) rotate(21deg)`;
      const sink = row.animate(
        [
          { transform: "none", opacity: 1, filter: "blur(0px)" },
          { transform: sunk, opacity: 0, filter: "blur(3px)" },
        ],
        { duration: 640, easing: EASE_FALL, fill: "forwards" },
      );
      animations.push(sink);
      await sink.finished;
      well?.ripple();
      setCount(links - 1);
      await sleep(1700, signal);
      button.classList.remove("is-pressed", "is-done");
      const emerge = row.animate(
        [
          { transform: sunk, opacity: 0, filter: "blur(3px)" },
          { transform: "none", opacity: 1, filter: "blur(0px)" },
        ],
        { duration: 620, easing: EASE_OUT, fill: "forwards" },
      );
      animations.push(emerge);
      await emerge.finished;
      setCount(links + 1);
      for (const animation of animations) animation.cancel();
      animations = [];
    } finally {
      busy = false;
    }
  };

  let userSignal: AbortSignal | undefined;
  button.addEventListener("click", () => {
    if (userSignal !== undefined && !busy) void cycle(userSignal).catch(() => {});
  });

  return {
    async play(signal) {
      userSignal = signal;
      for (;;) {
        await sleep(1600, signal);
        await cycle(signal);
      }
    },
    reset() {
      userSignal = undefined;
      for (const animation of animations) animation.cancel();
      animations = [];
      button.classList.remove("is-pressed", "is-done");
      setCount(12);
      busy = false;
    },
  };
};

// Open now: 80 scattered tabs settle into groups.

const tabsScene = ({ stage }: SceneContext): Scene => {
  const groups = must<HTMLElement>(stage, ".groups");
  const caption = must<HTMLElement>(stage, "[data-caption]");
  const pills = [...stage.querySelectorAll<HTMLElement>(".pills i")];
  const finishedCaption = caption.textContent;
  const scatteredCaption = caption.dataset["scattered"] ?? "";
  const random = mulberry32(7);

  // Scattered tabs stay inside the groups area, and the group titles step aside, so nothing
  // covers them.
  const scatter = (): void => {
    const bounds = groups.getBoundingClientRect();
    const rects = pills.map((pill) => pill.getBoundingClientRect());
    groups.classList.add("is-snapping", "is-scattered");
    pills.forEach((pill, index) => {
      const rect = rects[index];
      if (rect === undefined) return;
      const x =
        bounds.left + SCATTER_MARGIN + random() * (bounds.width - rect.width - 2 * SCATTER_MARGIN);
      const y =
        bounds.top + SCATTER_MARGIN + random() * (bounds.height - rect.height - 2 * SCATTER_MARGIN);
      const turn = Math.round((random() - 0.5) * 30);
      pill.style.transform = `translate(${x - rect.left}px, ${y - rect.top}px) rotate(${turn}deg)`;
      pill.style.transitionDelay = "0ms";
    });
  };

  const gather = async (): Promise<void> => {
    await nextFrame();
    groups.classList.remove("is-snapping", "is-scattered");
    pills.forEach((pill, index) => {
      pill.style.transitionDelay = `${index * TAB_STAGGER_MS}ms`;
      pill.style.transform = "";
    });
  };

  const clear = (): void => {
    groups.classList.remove("is-snapping", "is-scattered");
    for (const pill of pills) {
      pill.style.transform = "";
      pill.style.transitionDelay = "";
    }
  };

  return {
    async play(signal) {
      for (;;) {
        scatter();
        caption.textContent = scatteredCaption;
        await sleep(1100, signal);
        await gather();
        await sleep(900, signal);
        caption.textContent = finishedCaption;
        await sleep(4200, signal);
      }
    },
    reset() {
      clear();
      caption.textContent = finishedCaption;
    },
  };
};

// Search: a phrase is typed, understood, and answered.

// The phrase stays English on every page: the app reads typed phrases in English for now.
const QUERY = "what did I save about design last week";

const searchScene = ({ stage }: SceneContext): Scene => {
  const typed = must<HTMLElement>(stage, "[data-typed]");
  const finished = typed.innerHTML;
  const steps = [...stage.querySelectorAll<HTMLElement>("[data-s]")];

  return {
    async play(signal) {
      for (;;) {
        stage.classList.add("playing");
        stage.classList.remove("answered");
        typed.textContent = "";
        await sleep(700, signal);
        for (const character of QUERY) {
          typed.textContent = `${typed.textContent ?? ""}${character}`;
          await sleep(TYPE_DELAY_MS + Math.random() * 30, signal);
        }
        typed.innerHTML = finished;
        await sleep(350, signal);
        stage.classList.add("answered");
        for (const step of steps) {
          step.classList.add("in");
          await sleep(step.dataset["s"] === "1" ? 520 : 120, signal);
        }
        await sleep(5200, signal);
        for (const step of steps) step.classList.remove("in");
        await sleep(600, signal);
      }
    },
    reset() {
      stage.classList.remove("playing", "answered");
      typed.innerHTML = finished;
      for (const step of steps) step.classList.remove("in");
    },
  };
};

// Claude: a question, a tool call, an answer.

const claudeScene = ({ stage }: SceneContext): Scene => {
  const steps = [...stage.querySelectorAll<HTMLElement>("[data-s]")];
  const tool = must<HTMLElement>(stage, ".tool");
  const show = (index: number): void => steps[index]?.classList.add("in");

  return {
    async play(signal) {
      for (;;) {
        stage.classList.add("playing");
        tool.classList.remove("done");
        await sleep(800, signal);
        show(0);
        await sleep(900, signal);
        tool.classList.add("running");
        show(1);
        await sleep(1300, signal);
        tool.classList.replace("running", "done");
        await sleep(350, signal);
        show(2);
        await sleep(6000, signal);
        for (const step of steps) step.classList.remove("in");
        await sleep(700, signal);
      }
    },
    reset() {
      stage.classList.remove("playing");
      tool.classList.remove("running", "done");
      for (const step of steps) step.classList.remove("in");
    },
  };
};

const BUILDERS: Readonly<Record<string, (context: SceneContext) => Scene>> = {
  inbox: inboxScene,
  done: doneScene,
  tabs: tabsScene,
  search: searchScene,
  claude: claudeScene,
};

export const startScenes = (wells: ReadonlyMap<Element, Well>): void => {
  for (const stage of document.querySelectorAll<HTMLElement>("[data-scene]")) {
    const build = BUILDERS[stage.dataset["scene"] ?? ""];
    if (build === undefined) continue;
    const scene = build({ stage, wells });
    let controller: AbortController | undefined;
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries.some((entry) => entry.isIntersecting);
        if (visible && controller === undefined) {
          const own = new AbortController();
          controller = own;
          scene.play(own.signal).catch(() => {});
        } else if (!visible && controller !== undefined) {
          controller.abort();
          controller = undefined;
          scene.reset();
        }
      },
      { threshold: VISIBLE_RATIO },
    );
    observer.observe(stage);
  }
};
