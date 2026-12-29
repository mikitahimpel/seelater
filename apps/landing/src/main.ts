import { startScenes } from "./scenes.ts";
import { startTheme } from "./theme.ts";
import { createWell, type Well } from "./well.ts";

// How far the hero has to scroll to open the steps fully, in screens.
const HERO_TURN_SCREENS = 1.2;
// The well wakes with one ring shortly after it first draws.
const WAKE_DELAY_MS = 700;
const SMALL_WELL_STEPS = 5;

const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const wells = new Map<Element, Well>();

const clamp = (value: number, low: number, high: number): number =>
  Math.min(high, Math.max(low, value));

const startWells = (): void => {
  for (const stage of document.querySelectorAll<HTMLElement>(".well-stage")) {
    const canvas = stage.querySelector("canvas");
    if (canvas === null) continue;
    const kind = stage.dataset["well"];
    const well = createWell(canvas, {
      pointer: kind === "hero",
      still: reducedMotion,
      steps: kind === "hero" ? undefined : SMALL_WELL_STEPS,
    });
    wells.set(stage, well);
    stage.classList.add("is-live");
    if (kind === undefined) continue;
    stage.addEventListener("pointerdown", () => {
      well.ripple();
      stage.classList.add("touched");
    });
    if (kind === "hero") setTimeout(() => well.ripple(), WAKE_DELAY_MS);
  }
};

const turnWellsWithScroll = (): void => {
  const hero = document.querySelector(".hero-well");
  const closing = document.querySelector(".closing-well");
  let queued = false;
  const update = (): void => {
    queued = false;
    const screen = window.innerHeight;
    if (hero !== null) {
      wells.get(hero)?.setTurn(clamp(window.scrollY / (screen * HERO_TURN_SCREENS), 0, 1.5));
    }
    if (closing !== null) {
      const top = closing.getBoundingClientRect().top;
      wells.get(closing)?.setTurn(clamp(1 - top / screen, 0, 1.5));
    }
  };
  window.addEventListener(
    "scroll",
    () => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(update);
    },
    { passive: true },
  );
  update();
};

// Browsers without scroll-driven animations get the same lift from an observer. Content is never
// hidden: the lift is a transform only.
const revealWithObserver = (): void => {
  if (CSS.supports("animation-timeline", "view()")) return;
  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add("in");
        observer.unobserve(entry.target);
      }
    },
    { threshold: 0.15 },
  );
  for (const element of document.querySelectorAll(".rise, .device")) {
    element.classList.add("io-rise");
    observer.observe(element);
  }
};

const markReducedDone = (): void => {
  const row = document.querySelector("[data-done-row]");
  const button = document.querySelector("[data-done]");
  button?.addEventListener("click", () => row?.classList.toggle("is-sunk"));
};

// A language picked in the footer is kept, so / no longer follows the browser's language.
const rememberLanguage = (): void => {
  for (const link of document.querySelectorAll<HTMLAnchorElement>("[data-language]")) {
    link.addEventListener("click", () => {
      try {
        localStorage.setItem("seelater:language", link.dataset["language"] ?? "en");
      } catch {
        // Blocked storage: the link still opens the page, only the choice is not kept.
      }
    });
  }
};

startTheme();
rememberLanguage();
document.documentElement.classList.add("js");
startWells();
turnWellsWithScroll();
revealWithObserver();
if (reducedMotion) markReducedDone();
else startScenes(wells);
