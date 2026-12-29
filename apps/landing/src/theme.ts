// The System / Light / Dark switch in the header. The inline script in index.html has already set
// data-theme before the first paint; this keeps it in step with the control, the stored choice
// and the system, and swaps the screenshots that follow the theme.

type Choice = "system" | "light" | "dark";
type Scheme = "light" | "dark";

const STORAGE_KEY = "seelater:theme";
const CHOICES: ReadonlyArray<Choice> = ["system", "light", "dark"];
const THEME_COLORS: Record<Scheme, string> = { light: "#ffffff", dark: "#000000" };
const SYSTEM_DARK = "(prefers-color-scheme: dark)";

const root = document.documentElement;
const systemDark = window.matchMedia(SYSTEM_DARK);
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

const isChoice = (value: unknown): value is Choice => CHOICES.some((choice) => choice === value);

const storedChoice = (): Choice => {
  try {
    const stored = localStorage.getItem(STORAGE_KEY);
    return isChoice(stored) ? stored : "system";
  } catch {
    return "system";
  }
};

const store = (choice: Choice): void => {
  try {
    if (choice === "system") localStorage.removeItem(STORAGE_KEY);
    else localStorage.setItem(STORAGE_KEY, choice);
  } catch {
    // Blocked storage: the choice lasts until the page closes.
  }
};

const schemeOf = (choice: Choice): Scheme => {
  if (choice !== "system") return choice;
  return systemDark.matches ? "dark" : "light";
};

// A <picture> picks its source by the system setting; a chosen theme overrides that media query.
const syncPictures = (choice: Choice): void => {
  const media = choice === "system" ? SYSTEM_DARK : choice === "dark" ? "all" : "not all";
  for (const source of document.querySelectorAll<HTMLSourceElement>("source[data-scheme=dark]")) {
    source.media = media;
  }
};

const syncThemeColor = (choice: Choice): void => {
  const metas = document.querySelectorAll<HTMLMetaElement>('meta[name="theme-color"]');
  for (const meta of metas) {
    const own: Scheme = meta.media.includes("dark") ? "dark" : "light";
    meta.content = THEME_COLORS[choice === "system" ? own : choice];
  }
};

const syncControl = (choice: Choice): void => {
  for (const button of document.querySelectorAll<HTMLButtonElement>(".theme-switch [role=radio]")) {
    const checked = button.dataset["choice"] === choice;
    button.setAttribute("aria-checked", String(checked));
    button.tabIndex = checked ? 0 : -1;
  }
};

const apply = (choice: Choice): void => {
  root.dataset["theme"] = schemeOf(choice);
  root.dataset["themeChoice"] = choice;
  syncPictures(choice);
  syncThemeColor(choice);
  syncControl(choice);
};

interface ViewTransitionDocument {
  readonly startViewTransition?: (update: () => void) => unknown;
}

// One short crossfade (the duration is in landing.css); none under reduced motion.
const crossfade = (update: () => void): void => {
  const start = (document as ViewTransitionDocument).startViewTransition;
  if (start === undefined || reducedMotion.matches) {
    update();
    return;
  }
  root.dataset["themeSwitching"] = "";
  const transition = start.call(document, update) as { finished?: Promise<unknown> };
  void transition.finished?.finally(() => {
    delete root.dataset["themeSwitching"];
  });
};

const choose = (choice: Choice): void => {
  store(choice);
  if (schemeOf(choice) === root.dataset["theme"]) apply(choice);
  else crossfade(() => apply(choice));
};

const ARROW_STEPS: Record<string, number> = {
  ArrowRight: 1,
  ArrowDown: 1,
  ArrowLeft: -1,
  ArrowUp: -1,
};

const target = (key: string, index: number): number | undefined => {
  if (key === "Home") return 0;
  if (key === "End") return CHOICES.length - 1;
  const step = ARROW_STEPS[key];
  if (step === undefined) return undefined;
  return (index + step + CHOICES.length) % CHOICES.length;
};

const wireControl = (group: Element): void => {
  const buttons = [...group.querySelectorAll<HTMLButtonElement>("[role=radio]")];
  for (const [index, button] of buttons.entries()) {
    const choice = button.dataset["choice"];
    if (!isChoice(choice)) continue;
    button.addEventListener("click", () => choose(choice));
    button.addEventListener("keydown", (event) => {
      const next = target(event.key, index);
      if (next === undefined) return;
      event.preventDefault();
      const nextButton = buttons[next];
      const nextChoice = nextButton?.dataset["choice"];
      if (nextButton === undefined || !isChoice(nextChoice)) return;
      choose(nextChoice);
      nextButton.focus();
    });
  }
};

export const startTheme = (): void => {
  for (const group of document.querySelectorAll(".theme-switch")) wireControl(group);
  apply(storedChoice());
  systemDark.addEventListener("change", () => {
    const choice = storedChoice();
    if (choice === "system") crossfade(() => apply(choice));
  });
  // Another tab of the landing changed the choice.
  window.addEventListener("storage", (event) => {
    if (event.key === STORAGE_KEY) crossfade(() => apply(storedChoice()));
  });
};
