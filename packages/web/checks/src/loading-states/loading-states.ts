import * as Path from "node:path";
import { type Browser, chromium, type Page } from "playwright";
import * as CheckClock from "../fixtures/check-clock.ts";
import * as Fixtures from "../fixtures/layout-fixtures.ts";
import { type Box, boxes, record, shifts } from "./loading-states-probe.ts";
import * as PreviewImages from "../fixtures/preview-images.ts";
import * as PreviewServer from "../fixtures/preview-server.ts";

const port = Number(process.env["SEELATER_AUDIT_PORT"] ?? 4179);
const baseUrl = `http://localhost:${port}`;
const shots = process.argv.includes("--screenshots");

const apiDelay = Number(process.env["SEELATER_LOADING_API_DELAY"] ?? (shots ? 2500 : 800));
export const maxCls = 0.01;
export const maxOff = 1;

const viewports = [
  { name: "desktop", width: 1440, height: 900 },
  { name: "phone", width: 390, height: 844 },
] as const;

interface View {
  readonly name: string;
  readonly path: string;
  readonly loaded: string;
  readonly parts: Readonly<
    Record<string, readonly [skeleton: string, loaded: string, sides?: ReadonlyArray<Side>]>
  >;
}

const allSides = ["x", "y", "width", "height"] as const;
type Side = (typeof allSides)[number];

const header = "[data-slot=page-header]";
const size = ["x", "width", "height"] as const;

const views: ReadonlyArray<View> = [
  {
    name: "inbox",
    path: "/links",
    loaded: "[data-slot=link-day] [data-slot=link-row]",
    parts: {
      "page header": [header, header],
      filters: ["[role=radiogroup]", "[role=radiogroup]"],
      "group header": [
        "[data-state=loading] [data-slot=group-header]",
        "[data-slot=link-day] [data-slot=group-header]",
      ],
      row: ["[data-skeleton]", "[data-slot=link-row]"],
      preview: [
        "[data-skeleton] [data-shape=thumb]",
        "[data-slot=link-row] [data-slot=media-thumb]",
      ],
      "second row": [
        "[data-skeleton] + [data-skeleton]",
        "[data-slot=link-row] + [data-slot=link-row]",
      ],
    },
  },
  {
    name: "open-now",
    path: "/open-now",
    loaded: "[data-section] [data-tab]",
    parts: {
      "page header": [header, header],
      filter: [
        "[data-state=loading] [data-shape=chip]",
        "[data-slot=search-field]:not(header *)",
        ["x", "y", "height"],
      ],
      "group header": [
        "[data-state=loading] [data-slot=group-header]",
        "[data-section] [data-slot=group-header]",
      ],
      row: ["[data-skeleton]", "[data-tab]"],
      icon: ["[data-skeleton] [data-shape=icon]", "[data-tab] [data-slot=site-icon]"],
      "second row": ["[data-skeleton] + [data-skeleton]", "[data-tab] + [data-tab]"],
    },
  },
  {
    name: "link",
    path: `/links/${Fixtures.articleLinkId}`,
    loaded: "[data-slot=link-details] h1",
    parts: {
      preview: ["[data-state=loading] [data-shape=hero]", "[data-slot=media-hero]"],
      kind: [
        "[data-state=loading] [data-shape=badge]",
        "[data-slot=link-kind]",
        ["x", "y", "height"],
      ],
      title: ["[data-state=loading] [data-shape=title]", "[data-slot=link-details] h1", ["x", "y"]],
      open: ["[data-state=loading] [data-shape=control]", "[data-action=open]", size],
    },
  },
  {
    name: "settings-account",
    path: "/settings/account",
    loaded: "[data-test=profile]",
    parts: {
      "page header": [header, header],
      "profile row": [
        "[data-test=account] [data-state=loading] [data-skeleton]",
        "[data-test=profile]",
      ],
    },
  },
  {
    name: "settings-members",
    path: "/settings/members",
    loaded: "[data-test=member]",
    parts: {
      "page header": [header, header],
      "first row": [
        "[data-test=members] [data-state=loading] [data-skeleton]",
        "[data-test=member]",
      ],
    },
  },
  {
    name: "settings-developer",
    path: "/settings/developer",
    loaded: "[data-test=token]",
    parts: {
      "page header": [header, header],
      "first row": ["[data-test=tokens] [data-state=loading] [data-skeleton]", "[data-test=token]"],
    },
  },
  {
    name: "settings",
    path: "/settings/devices",
    loaded: "[data-test=device]",
    parts: {
      "page header": [header, header],
      "source row": ["#connections > [data-state=loading] [data-skeleton]", "[data-source]"],
      "last source row": [
        "#connections > [data-state=loading] [data-skeleton]:last-child",
        "[data-source]:last-child",
      ],
      "device row": [
        "[data-state=loading] [data-skeleton]:has([data-shape=chip]):not(:has([data-slot=status-dot]))",
        "[data-test=device]",
      ],
    },
  },
];

const shotOnly = [
  { name: "today", path: "/today" },
  { name: "search", path: "/links?q=garden" },
] as const;

const passes = viewports.flatMap((viewport) =>
  (shots ? (["light", "dark"] as const) : (["light"] as const)).map((scheme) => ({
    viewport,
    scheme,
  })),
);

const emptyViews = [
  { name: "inbox-empty", path: "/links", loaded: "[data-slot=start-saving]" },
  { name: "open-now-empty", path: "/open-now", loaded: "[data-slot=start-saving]" },
  { name: "settings-empty", path: "/settings/devices", loaded: "[data-test=no-devices]" },
] as const;

const sleep = (millis: number) => new Promise((resolve) => setTimeout(resolve, millis));

const answer = async (page: Page, data: "seeded" | "empty") => {
  const fixtures =
    data === "seeded" ? Fixtures.seeded(CheckClock.now()) : Fixtures.empty(CheckClock.now());
  await page.route(`${PreviewImages.origin}**`, (route) =>
    route.fulfill({
      contentType: "image/svg+xml",
      body: PreviewImages.forUrl(route.request().url()),
    }),
  );
  await page.addInitScript(PreviewImages.faviconShim);
  await page.route(PreviewImages.isFavicon, (route) =>
    route.fulfill({
      contentType: "image/svg+xml",
      body: PreviewImages.favicon(route.request().url()),
    }),
  );
  await page.route("**/api/**", async (route) => {
    const request = route.request();
    const url = new URL(request.url());
    const body = fixtures.answer(request.method(), url);
    if (!url.pathname.endsWith("/auth/me")) await sleep(apiDelay);
    return body === undefined
      ? route.fulfill({ status: 404, json: { _tag: "NotFound" } })
      : route.fulfill({ json: body });
  });
};

const todayFirst = async (page: Page): Promise<Array<string>> => {
  const day = page.locator("[data-slot=link-day]").first();
  const label = (await day.locator("[data-slot=group-header]").innerText()).trim().split("\n")[0];
  const rows = await day.locator("[data-slot=link-row]").count();
  return /^today$/i.test(label ?? "") && rows >= 2
    ? []
    : [
        `day groups: the Inbox opens on "${label}" with ${rows} row(s), not on Today with 2 or more`,
      ];
};

const differences = (
  name: string,
  skeleton: Box | null,
  loaded: Box | null,
  sides: ReadonlyArray<Side>,
): Array<string> => {
  if (skeleton === null) return [`${name}: no skeleton for it`];
  if (loaded === null) return [`${name}: not on the loaded page`];
  return sides
    .filter((side) => Math.abs(skeleton[side] - loaded[side]) > maxOff)
    .map(
      (side) =>
        `${name}: ${side} ${skeleton[side].toFixed(1)} while loading, ${loaded[side].toFixed(1)} loaded`,
    );
};

const main = async (appDir: string) => {
  const shotsDir = Path.resolve(appDir, "../../docs/screenshots");
  const server = await PreviewServer.serve(appDir, port);
  let browser: Browser | undefined;
  const problems: Array<string> = [];
  try {
    browser = await chromium.launch();
    for (const { viewport, scheme } of passes) {
      const suffix = scheme === "dark" ? "-dark" : "";
      const context = await CheckClock.newContext(browser, {
        viewport: { width: viewport.width, height: viewport.height },
        colorScheme: scheme,
        deviceScaleFactor: shots ? 2 : 1,
      });
      const open = async (path: string, data: "seeded" | "empty") => {
        const page = await context.newPage();
        await answer(page, data);
        await page.addInitScript(record);
        await page.goto(`${baseUrl}${path}`);
        return page;
      };
      const settle = async (page: Page, loaded: string) => {
        await page.locator(loaded).first().waitFor();
        await page.waitForLoadState("networkidle");
        await page.evaluate("document.fonts.ready");
        await sleep(500);
        return page.locator("body").evaluate(shifts);
      };
      const report = (name: string, cls: number, found: ReadonlyArray<string>) => {
        console.log(
          `${found.length === 0 ? "✓" : "✗"} ${name} · ${viewport.name}  CLS ${cls.toFixed(4)}`,
        );
        for (const problem of found) problems.push(`${name} · ${viewport.name}: ${problem}`);
      };

      for (const view of views) {
        const page = await open(view.path, "seeded");
        const found: Array<string> = [];
        const skeletonSelectors = Object.fromEntries(
          Object.entries(view.parts).map(([name, [skeleton]]) => [name, skeleton]),
        );
        const loadedSelectors = Object.fromEntries(
          Object.entries(view.parts).map(([name, [, loaded]]) => [name, loaded]),
        );
        const shown = await page
          .locator("[data-state=loading]")
          .first()
          .waitFor({ timeout: apiDelay + 5000 })
          .then(
            () => true,
            () => false,
          );
        if (!shown) found.push("the skeleton never showed");
        await page.evaluate("document.fonts.ready");
        const before = await page.locator("body").evaluate(boxes, skeletonSelectors);
        if (shots) {
          await page.screenshot({
            path: Path.join(
              shotsDir,
              `loading-${view.name}-${viewport.name}${suffix}-skeleton.png`,
            ),
          });
        }
        const { cls, moved } = await settle(page, view.loaded);
        const after = await page.locator("body").evaluate(boxes, loadedSelectors);
        if (shots) {
          await page.screenshot({
            path: Path.join(shotsDir, `loading-${view.name}-${viewport.name}${suffix}-loaded.png`),
          });
        }
        if (shown) {
          for (const [name, [, , sides]] of Object.entries(view.parts)) {
            found.push(
              ...differences(name, before[name] ?? null, after[name] ?? null, sides ?? allSides),
            );
          }
        }
        if (view.name === "inbox") found.push(...(await todayFirst(page)));
        if (cls > maxCls) found.push(`CLS ${cls.toFixed(4)} > ${maxCls}: ${moved.join("; ")}`);
        report(view.name, cls, found);
        await page.close();
      }

      if (shots) {
        for (const view of shotOnly) {
          const page = await open(view.path, "seeded");
          await page
            .locator("[data-state=loading]")
            .first()
            .waitFor({ timeout: apiDelay + 5000 });
          await page.evaluate("document.fonts.ready");
          await page.screenshot({
            path: Path.join(
              shotsDir,
              `loading-${view.name}-${viewport.name}${suffix}-skeleton.png`,
            ),
          });
          await page.close();
        }
      }

      for (const view of emptyViews) {
        const page = await open(view.path, "empty");
        const { cls, moved } = await settle(page, view.loaded);
        report(
          view.name,
          cls,
          cls > maxCls ? [`CLS ${cls.toFixed(4)} > ${maxCls}: ${moved.join("; ")}`] : [],
        );
        await page.close();
      }
      await context.close();
    }
  } finally {
    await browser?.close();
    if (server?.pid !== undefined) process.kill(-server.pid, "SIGTERM");
  }

  if (problems.length > 0) {
    console.error(`\n${problems.length} loading state problem(s):\n`);
    for (const problem of problems) console.error(`  ${problem}`);
    process.exitCode = 1;
  } else {
    console.log(
      `\nLoading states passed (api ${apiDelay} ms, CLS ≤ ${maxCls}, boxes ± ${maxOff}px).`,
    );
  }
};

export const run = async (appDir: string): Promise<void> => {
  try {
    await main(appDir);
  } catch (error) {
    console.error(error);
    process.exitCode = 1;
  }
};
