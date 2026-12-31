// The HTML of the whole set as one strip: frames side by side, cut into App Store pictures, so
// objects may run across the seams between frames. Coordinates are points of one 440 x 956 frame.

export type Assets = {
  readonly capture: (key: string) => string;
  readonly bezel: string;
  readonly icon: string;
  // A picture of the web app from docs/screenshots.
  readonly docs: (file: string) => string;
  readonly fontText: string;
  readonly fontMono: string;
};

// A region of a capture in its points (440 x 956), or of another picture in its own units.
export type Crop = readonly [x: number, y: number, width: number, height: number];

type Placement = {
  readonly x: number;
  readonly y: number;
  readonly rot?: number;
  readonly z?: number;
  readonly blur?: number;
  readonly dim?: number;
};

// Apple's bezel picture is 1470 x 3000 with the 1320 x 2868 screen at 75, 66.
const BEZEL = { width: 1470, height: 3000, left: 75, top: 66, screenWidth: 1320 } as const;
// The iPhone 17 Pro Max display corner, as a share of the screen's width.
const SCREEN_CORNER = 62 / 440;
// The capture's width in points; crops are measured in them.
const CAPTURE_WIDTH = 440;
// The web app's screenshots in docs/screenshots are 1440 wide.
const DOCS_WIDTH = 1440;

function escapeHtml(text: string): string {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function filters(placement: Placement): string {
  const parts = [
    placement.blur === undefined ? "" : `blur(${placement.blur}px)`,
    placement.dim === undefined ? "" : `brightness(${placement.dim})`,
  ].filter((part) => part !== "");
  return parts.length === 0 ? "" : `--filter:${parts.join(" ")};`;
}

function box(placement: Placement, width: number, height?: number): string {
  const heightRule = height === undefined ? "" : `height:${height}px;`;
  return [
    `left:${placement.x}px;top:${placement.y}px;width:${width}px;${heightRule}`,
    `z-index:${placement.z ?? 2};--rot:${placement.rot ?? 0}deg;${filters(placement)}`,
  ].join("");
}

export function makeKit(assets: Assets) {
  // The app in Apple's bezel. w is the bezel's width; tilt turns it about its vertical axis.
  function phone(p: Placement & { w: number; capture: string; tilt?: number }): string {
    const k = p.w / BEZEL.width;
    const screenWidth = BEZEL.screenWidth * k;
    const shot = [
      `left:${BEZEL.left * k}px;top:${BEZEL.top * k}px;width:${screenWidth}px;`,
      `border-radius:${SCREEN_CORNER * screenWidth}px`,
    ].join("");
    return `<div class="phone" style="${box(p, p.w, BEZEL.height * k)}--tilt:${p.tilt ?? 0}deg">
      <img class="shot" src="${assets.capture(p.capture)}" style="${shot}" alt="">
      <img class="bezel" src="${assets.bezel}" alt=""></div>`;
  }

  // Real UI lifted out of a capture and shown at scale s, with a shadow and a hairline edge.
  function lift(p: Placement & { capture: string; crop: Crop; s: number; radius: number }): string {
    const [cx, cy, cw, ch] = p.crop;
    const picture = [
      `border-radius:${p.radius}px;background-image:url('${assets.capture(p.capture)}');`,
      `background-size:${CAPTURE_WIDTH * p.s}px auto;`,
      `background-position:${-cx * p.s}px ${-cy * p.s}px`,
    ].join("");
    return `<div class="lift" style="${box(p, cw * p.s, ch * p.s)}${picture}"></div>`;
  }

  // The web app in a plain window: a bar and the page, nothing drawn of an operating system.
  function browser(p: Placement & { w: number; file: string; crop: Crop; tilt?: number }): string {
    const [cx, cy, cw, ch] = p.crop;
    const s = p.w / cw;
    const page = [
      `height:${ch * s}px;background-image:url('${assets.docs(p.file)}');`,
      `background-size:${DOCS_WIDTH * s}px auto;background-position:${-cx * s}px ${-cy * s}px`,
    ].join("");
    return `<div class="browser" style="${box(p, p.w)}--tilt:${p.tilt ?? 0}deg">
      <div class="bar"><i></i><i></i><i></i><span>app.seelater.link</span></div>
      <div class="page" style="${page}"></div></div>`;
  }

  // The app icon as an object: its own picture in the iOS corner shape, with a real shadow.
  function icon(p: Placement & { w: number }): string {
    return `<div class="icon" style="${box(p, p.w, p.w)}"><img src="${assets.icon}" alt=""></div>`;
  }

  // The share extension's confirmation as a system card: neutral dark material, its own words.
  function saved(p: Placement & { w: number }): string {
    return `<div class="saved" style="${box(p, p.w)}"><img src="${assets.icon}" alt="">
      <div><b><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10.5"/>
      <path d="M7.5 12.4l3 3 6-6.4"/></svg>Saved to SeeLater</b>
      <span>It uploads in the background, also if you're offline now.</span></div></div>`;
  }

  return { phone, lift, browser, icon, saved };
}

export type Kit = ReturnType<typeof makeKit>;

export type StripPage = {
  readonly language: string;
  readonly frameWidth: number;
  readonly frameHeight: number;
  readonly zoom: number;
  readonly styles: string;
  readonly assets: Assets;
  readonly headers: ReadonlyArray<{ readonly eyebrow: string; readonly title: string }>;
  // Every object of every frame, already placed on the strip.
  readonly objects: string;
};

function header(index: number, frameWidth: number, eyebrow: string, title: string): string {
  const lines = escapeHtml(title).replaceAll("\n", "<br>");
  return `<header style="left:${index * frameWidth}px"><p>${escapeHtml(eyebrow)}</p>
    <h1>${lines}</h1></header>`;
}

export function render(page: StripPage): string {
  const fonts = `@font-face { font-family: "SF Pro Strip"; src: url("${page.assets.fontText}");
      font-weight: 1 1000; }
    @font-face { font-family: "SF Mono Strip"; src: url("${page.assets.fontMono}");
      font-weight: 1 1000; }`;
  const headers = page.headers.map((h, index) =>
    header(index, page.frameWidth, h.eyebrow, h.title),
  );
  const width = page.headers.length * page.frameWidth;
  return `<!doctype html>
<html lang="${page.language}" data-theme="dark" style="--zoom:${page.zoom}">
<head><meta charset="utf-8"><style>${fonts}\n${page.styles}</style></head>
<body><div class="strip" style="width:${width}px;height:${page.frameHeight}px">
<div class="grain"></div>
${headers.join("\n")}
${page.objects}
</div></body>
</html>`;
}
