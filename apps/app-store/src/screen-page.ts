// The HTML of one App Store screen: a short headline over the app as the Simulator showed it.

export type Direction = "paper" | "well" | "bleed";

export type ScreenPage = {
  readonly direction: Direction;
  readonly language: string;
  readonly eyebrow: string;
  readonly title: string;
  // The first screen of the well direction opens on the mark itself.
  readonly opening: boolean;
  readonly zoom: number;
  readonly styles: string;
  readonly captureUrl: string;
  readonly bezelUrl: string;
};

const STEPS = 7;

export function themeOf(direction: Direction): "light" | "dark" {
  return direction === "well" ? "dark" : "light";
}

function escapeHtml(text: string): string {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function mark(): string {
  const steps = Array.from({ length: STEPS }, (_, index) => `<i style="--i:${index}"></i>`);
  return `<div class="mark" aria-hidden="true">${steps.join("")}<i class="core"></i></div>`;
}

function app(page: ScreenPage): string {
  if (page.direction === "bleed") {
    return `<div class="screen"><img src="${page.captureUrl}" alt=""></div>`;
  }
  return [
    '<div class="device">',
    `<img class="shot" src="${page.captureUrl}" alt="">`,
    `<img class="bezel" src="${page.bezelUrl}" alt="">`,
    "</div>",
  ].join("");
}

export function render(page: ScreenPage): string {
  const opening = page.direction === "well" && page.opening;
  const bodyClass = opening ? `${page.direction} opening` : page.direction;
  return `<!doctype html>
<html lang="${page.language}" data-theme="${themeOf(page.direction)}" style="--zoom:${page.zoom}">
<head><meta charset="utf-8"><style>${page.styles}</style></head>
<body class="${bodyClass}">
${opening ? mark() : ""}
<header>
<p class="eyebrow"><span class="dot"></span>${escapeHtml(page.eyebrow)}</p>
<h1>${escapeHtml(page.title)}</h1>
</header>
${app(page)}
</body>
</html>`;
}
