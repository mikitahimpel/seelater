// The mark's well drawn live on a canvas: steps of rounded squares, each turned 7° from the one
// above, falling toward a lit core. It leans toward the pointer, opens with scroll and rings on a
// click. Light comes from the core only.

const STEP_TURN = (7 * Math.PI) / 180;
// Extra turn per step when the page has scrolled a full screen: the steps open like a dial.
const SCROLL_TURN = (3.5 * Math.PI) / 180;
const STEPS = 7;
const SHRINK = 0.79;
const PLATE = 0.98;
const CORE_SIZE = 0.16;
const MAX_DPR = 2;
// A squircle's exponent: 5 is the mark's soft corner.
const SQUIRCLE_EXPONENT = 5;
const SQUIRCLE_POINTS = 72;
const RIPPLE_SECONDS = 2.6;
const RING_SECONDS = 1.5;
// Seconds a ripple takes to reach the next step down.
const RIPPLE_STEP_DELAY = 0.075;

const UNIT_SQUIRCLE: ReadonlyArray<readonly [number, number]> = Array.from(
  { length: SQUIRCLE_POINTS },
  (_, index) => {
    const angle = (index / SQUIRCLE_POINTS) * Math.PI * 2;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const power = 2 / SQUIRCLE_EXPONENT;
    return [Math.sign(cos) * Math.abs(cos) ** power, Math.sign(sin) * Math.abs(sin) ** power];
  },
);

const squircle = (cx: number, cy: number, size: number, rotation: number): Path2D => {
  const path = new Path2D();
  const cos = Math.cos(rotation);
  const sin = Math.sin(rotation);
  const half = size / 2;
  UNIT_SQUIRCLE.forEach(([ux, uy], index) => {
    const x = ux * half;
    const y = uy * half;
    const px = cx + x * cos - y * sin;
    const py = cy + x * sin + y * cos;
    if (index === 0) path.moveTo(px, py);
    else path.lineTo(px, py);
  });
  path.closePath();
  return path;
};

const clamp = (value: number, low: number, high: number): number =>
  Math.min(high, Math.max(low, value));

const easeOut = (t: number): number => 1 - (1 - clamp(t, 0, 1)) ** 3;

const mix = (from: number, to: number, t: number): number => from + (to - from) * t;

/** A damped spring that settles on a moving target without overshoot. */
class Spring {
  value = 0;
  target = 0;
  private velocity = 0;
  constructor(
    private readonly stiffness = 90,
    private readonly damping = 19,
  ) {}
  step(dt: number): void {
    const force = (this.target - this.value) * this.stiffness - this.velocity * this.damping;
    this.velocity += force * dt;
    this.value += this.velocity * dt;
  }
}

type Ripple = { readonly start: number };

export type WellOptions = {
  /** Lean toward the pointer anywhere on the page. */
  readonly pointer: boolean;
  /** A single still frame, no loop. */
  readonly still: boolean;
  /** Fewer steps for a small well. */
  readonly steps?: number | undefined;
};

export type Well = {
  ripple(): void;
  setTurn(turn: number): void;
  destroy(): void;
};

export const createWell = (canvas: HTMLCanvasElement, options: WellOptions): Well => {
  const context = canvas.getContext("2d");
  if (context === null) return { ripple() {}, setTurn() {}, destroy() {} };
  const ctx = context;
  const steps = options.steps ?? STEPS;
  const leanX = new Spring();
  const leanY = new Spring();
  const turn = new Spring(40, 12);
  const ripples: Array<Ripple> = [];
  let running = false;
  let frame = 0;
  let last = 0;
  let size = 0;

  const resize = (): void => {
    const rect = canvas.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR);
    size = Math.round(rect.width * dpr);
    canvas.width = size;
    canvas.height = size;
  };

  const draw = (now: number): void => {
    ctx.clearRect(0, 0, size, size);
    const seconds = now / 1000;
    for (let index = ripples.length - 1; index >= 0; index -= 1) {
      const ripple = ripples[index];
      if (ripple !== undefined && seconds - ripple.start > RIPPLE_SECONDS) ripples.splice(index, 1);
    }
    const plate = size * PLATE;
    const cx = size / 2;
    const cy = size / 2;
    let flash = 0;
    for (const ripple of ripples)
      flash = Math.max(flash, Math.exp(-(seconds - ripple.start) * 2.4));

    const coreX = cx + leanX.value * size * 0.05;
    const coreY = cy + leanY.value * size * 0.05;

    for (let step = 0; step < steps; step += 1) {
      const depth = step / steps;
      let levelSize = plate * SHRINK ** step;
      let rotation = step * (STEP_TURN + turn.value * SCROLL_TURN);
      // A slow wave of breathing travelling toward the core.
      levelSize *= 1 + 0.006 * Math.sin(seconds * 0.9 - step * 0.7);
      for (const ripple of ripples) {
        const phase = seconds - ripple.start - step * RIPPLE_STEP_DELAY;
        if (phase <= 0) continue;
        const pulse = Math.exp(-phase * 3.2) * Math.sin(phase * 14);
        levelSize *= 1 + 0.035 * pulse;
        rotation += 0.05 * pulse * depth;
      }
      const lx = mix(cx, coreX, depth ** 1.2);
      const ly = mix(cy, coreY, depth ** 1.2);
      const path = squircle(lx, ly, levelSize, rotation);
      const top = ly - levelSize / 2;

      ctx.save();
      if (step === 0) {
        const body = ctx.createLinearGradient(0, top, 0, top + levelSize);
        body.addColorStop(0, "#34363c");
        body.addColorStop(1, "#16171a");
        ctx.fillStyle = body;
      } else {
        const shade = Math.round(mix(0x20, 0x0d, depth));
        ctx.fillStyle = `rgb(${shade} ${shade + 1} ${shade + 3})`;
      }
      ctx.fill(path);
      ctx.clip(path);

      // The lip: the step's top edge is shaded, as if the light came from above.
      const lip = ctx.createLinearGradient(0, top, 0, top + levelSize * 0.5);
      lip.addColorStop(0, "rgb(0 0 0 / 0.55)");
      lip.addColorStop(1, "rgb(0 0 0 / 0)");
      ctx.strokeStyle = lip;
      ctx.lineWidth = levelSize * 0.07;
      ctx.stroke(path);

      // Warm light from the core, stronger the deeper the step.
      const warm = ctx.createRadialGradient(coreX, coreY, 0, coreX, coreY, levelSize * 0.8);
      warm.addColorStop(0, "rgb(255 122 46 / 0.55)");
      warm.addColorStop(1, "rgb(255 122 46 / 0)");
      ctx.globalCompositeOperation = "screen";
      ctx.globalAlpha = clamp(0.1 + 0.55 * depth ** 1.3 + flash * 0.3 * depth, 0, 1);
      ctx.fillStyle = warm;
      ctx.fill(path);
      ctx.restore();

      const rim = ctx.createLinearGradient(0, top, 0, top + levelSize);
      rim.addColorStop(0, "rgb(255 154 85 / 0.2)");
      rim.addColorStop(1, "rgb(255 192 138 / 0.95)");
      ctx.save();
      ctx.globalAlpha = step === 0 ? 0.28 : 0.2 + 0.5 * depth;
      ctx.strokeStyle = rim;
      ctx.lineWidth = Math.max(1, size * 0.0032);
      ctx.stroke(path);
      ctx.restore();
    }

    for (const ripple of ripples) {
      const progress = (seconds - ripple.start) / RING_SECONDS;
      if (progress >= 1) continue;
      const ringSize = plate * mix(CORE_SIZE, 1.02, easeOut(progress));
      ctx.save();
      ctx.globalAlpha = (1 - progress) ** 1.6 * 0.55;
      ctx.strokeStyle = "#ff9a55";
      ctx.lineWidth = Math.max(1, size * 0.004);
      ctx.stroke(squircle(coreX, coreY, ringSize, STEP_TURN * steps * 0.5 * (1 - progress)));
      ctx.restore();
    }

    const coreSize = plate * CORE_SIZE * (1 + flash * 0.12);
    const coreRotation = steps * (STEP_TURN + turn.value * SCROLL_TURN);
    ctx.save();
    ctx.globalCompositeOperation = "screen";
    const bloom = ctx.createRadialGradient(coreX, coreY, 0, coreX, coreY, coreSize * 1.7);
    bloom.addColorStop(0, `rgb(255 122 46 / ${0.8 + flash * 0.2})`);
    bloom.addColorStop(1, "rgb(255 122 46 / 0)");
    ctx.fillStyle = bloom;
    ctx.fillRect(0, 0, size, size);
    ctx.restore();
    const core = squircle(coreX, coreY, coreSize, coreRotation);
    const fill = ctx.createRadialGradient(
      coreX,
      coreY - coreSize * 0.08,
      0,
      coreX,
      coreY,
      coreSize * 0.62,
    );
    fill.addColorStop(0, "#fff6e6");
    fill.addColorStop(0.3, "#ffc483");
    fill.addColorStop(0.72, "#f78a42");
    fill.addColorStop(1, "#e0662a");
    ctx.fillStyle = fill;
    ctx.fill(core);
  };

  const tick = (time: number): void => {
    if (!running) return;
    const dt = Math.min((time - last) / 1000, 1 / 30);
    last = time;
    leanX.step(dt);
    leanY.step(dt);
    turn.step(dt);
    draw(time);
    frame = requestAnimationFrame(tick);
  };

  const start = (): void => {
    if (running || options.still) return;
    running = true;
    last = performance.now();
    frame = requestAnimationFrame(tick);
  };
  const stop = (): void => {
    running = false;
    cancelAnimationFrame(frame);
  };

  const onPointerMove = (event: PointerEvent): void => {
    const rect = canvas.getBoundingClientRect();
    const dx = (event.clientX - (rect.left + rect.width / 2)) / (window.innerWidth / 2);
    const dy = (event.clientY - (rect.top + rect.height / 2)) / (window.innerHeight / 2);
    leanX.target = clamp(dx, -1, 1);
    leanY.target = clamp(dy, -1, 1);
  };
  const onPointerLeave = (): void => {
    leanX.target = 0;
    leanY.target = 0;
  };

  const observer = new IntersectionObserver((entries) => {
    const visible = entries.some((entry) => entry.isIntersecting);
    if (visible) start();
    else stop();
  });
  const resizeObserver = new ResizeObserver(() => {
    resize();
    if (!running) draw(performance.now());
  });

  resize();
  draw(performance.now());
  observer.observe(canvas);
  resizeObserver.observe(canvas);
  if (options.pointer && !options.still) {
    window.addEventListener("pointermove", onPointerMove, { passive: true });
    document.documentElement.addEventListener("pointerleave", onPointerLeave);
  }

  return {
    ripple() {
      if (options.still) return;
      ripples.push({ start: performance.now() / 1000 });
    },
    setTurn(value: number) {
      turn.target = value;
      if (options.still) {
        turn.value = value;
        draw(performance.now());
      }
    },
    destroy() {
      stop();
      observer.disconnect();
      resizeObserver.disconnect();
      window.removeEventListener("pointermove", onPointerMove);
    },
  };
};
