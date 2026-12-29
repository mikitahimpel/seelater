import * as Fs from "node:fs";
import * as Path from "node:path";
import { type Browser, chromium, type CDPSession, type Page } from "playwright";
import * as CheckClock from "../fixtures/check-clock.ts";
import * as Fixtures from "../fixtures/layout-fixtures.ts";
import * as PreviewImages from "../fixtures/preview-images.ts";
import * as PreviewServer from "../fixtures/preview-server.ts";
import { arm, read, type Switch } from "./tab-switch-probe.ts";

const port = Number(process.env["SEELATER_AUDIT_PORT"] ?? 4179);
const baseUrl = `http://localhost:${port}`;

export const budgetMillis = 100;

const cpu = Number(process.env["SEELATER_SWITCH_CPU"] ?? 1);
const apiDelay = Number(process.env["SEELATER_SWITCH_API_DELAY"] ?? 300);
const slowNetwork = process.env["SEELATER_SWITCH_NETWORK"] === "slow";
const profileDir = process.env["SEELATER_SWITCH_PROFILE"];
const measuring =
  cpu !== 1 || slowNetwork || process.env["SEELATER_SWITCH_API_DELAY"] !== undefined;

interface Tab {
  readonly label: string;
  readonly title: string;
  readonly rows: string;
  readonly data: string;
}

const tabs = {
  inbox: {
    label: "Inbox",
    title: "Inbox",
    rows: "[data-slot=link-day] [data-slot=link-row]",
    data: "/api/links",
  },
  openNow: {
    label: "Open now",
    title: "Open now",
    rows: "[data-section] [data-tab]",
    data: "/api/tabs",
  },
} as const satisfies Record<string, Tab>;

const freshMillis = 1700;

const sleep = (millis: number) => new Promise((resolve) => setTimeout(resolve, millis));

const elsewhere = { id: "seed-link-elsewhere", title: "Saved on another device" };

interface Api {
  readonly requests: Array<string>;
  savedElsewhere: boolean;
}

const answer = async (page: Page, api: Api) => {
  const { requests } = api;
  const fixtures = Fixtures.seeded(CheckClock.now());
  const withElsewhere = (body: unknown) => {
    const feed = body as { readonly items?: ReadonlyArray<Record<string, unknown>> };
    const first = feed.items?.[0];
    return first === undefined
      ? body
      : {
          ...feed,
          items: [
            { ...first, ...elsewhere, url: "https://example.com/elsewhere", status: "new" },
            ...feed.items!,
          ],
        };
  };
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
    requests.push(url.pathname);
    const answered = fixtures.answer(request.method(), url);
    const body =
      api.savedElsewhere && request.method() === "GET" && url.pathname === "/api/links"
        ? withElsewhere(answered)
        : answered;
    await sleep(apiDelay);
    return body === undefined
      ? route.fulfill({ status: 404, json: { _tag: "NotFound" } })
      : route.fulfill({ json: body });
  });
};

interface Row {
  readonly step: string;
  readonly what: string;
  readonly millis: number | null;
  readonly problems: ReadonlyArray<string>;
}

const walk = async (browser: Browser): Promise<ReadonlyArray<Row>> => {
  const rows: Array<Row> = [];
  {
    const context = await CheckClock.newContext(browser, {
      viewport: { width: 1440, height: 900 },
      colorScheme: "light",
      deviceScaleFactor: 1,
    });
    const page = await context.newPage();
    const errors: Array<string> = [];
    page.on("pageerror", (error) => errors.push(error.message));
    const api: Api = { requests: [], savedElsewhere: false };
    const { requests } = api;
    await answer(page, api);
    const cdp: CDPSession = await context.newCDPSession(page);
    if (slowNetwork) {
      await cdp.send("Network.emulateNetworkConditions", {
        offline: false,
        latency: 150,
        downloadThroughput: (1.6 * 1024 * 1024) / 8,
        uploadThroughput: (750 * 1024) / 8,
      });
    }

    const idleLoad = page.waitForRequest(
      (request) => new URL(request.url()).pathname === "/api/tabs",
    );
    await page.goto(`${baseUrl}/links`);
    await page.locator(tabs.inbox.rows).first().waitFor();
    await idleLoad;
    await sleep(apiDelay + 250);
    await page.waitForLoadState("networkidle");
    if (cpu !== 1) await cdp.send("Emulation.setCPUThrottlingRate", { rate: cpu });

    let switches = 0;
    const go = async (step: string, tab: Tab): Promise<Switch> => {
      switches += 1;
      const body = page.locator("body");
      await body.evaluate(arm, { title: tab.title, rows: tab.rows });
      requests.length = 0;
      if (profileDir !== undefined) {
        await cdp.send("Profiler.enable");
        await cdp.send("Profiler.start");
      }
      await page.getByRole("navigation", { name: "Main" }).getByText(tab.label).click();
      await page.waitForFunction(
        "window.__tabSwitch !== undefined && window.__tabSwitch.painted !== null",
        undefined,
        { timeout: 30_000 },
      );
      if (profileDir !== undefined) {
        const { profile } = await cdp.send("Profiler.stop");
        Fs.mkdirSync(profileDir, { recursive: true });
        Fs.writeFileSync(
          Path.join(
            profileDir,
            `${String(switches).padStart(2, "0")}-${step.replaceAll(/[^a-z0-9]+/gi, "-")}.cpuprofile`,
          ),
          JSON.stringify(profile),
        );
      }
      return body.evaluate(read);
    };

    const first = async (tab: Tab) => {
      const step = `first visit: ${tab.label}`;
      const shown = await go(step, tab);
      rows.push({
        step,
        what: "layout",
        millis: shown.layout,
        problems: shown.layout! > budgetMillis ? [`layout after ${budgetMillis} ms`] : [],
      });
      rows.push({
        step,
        what: "rows",
        millis: shown.painted,
        problems: [
          ...(shown.painted! > budgetMillis ? [`rows after ${budgetMillis} ms`] : []),
          ...(shown.skeleton ? ["showed a skeleton"] : []),
        ],
      });
      await page.waitForLoadState("networkidle");
    };

    const again = async (tab: Tab, { scrollY = 0, hover = false } = {}) => {
      const step = `${hover ? "hovered" : "visited"}: ${tab.label}`;
      await sleep(freshMillis);
      if (hover) {
        requests.length = 0;
        await page.mouse.move(700, 500);
        await page.getByRole("navigation", { name: "Main" }).getByText(tab.label).hover();
        await sleep(apiDelay + 250);
        await page.waitForLoadState("networkidle");
      }
      const hovered = [...requests];
      const painted = await go(step, tab);
      await sleep(apiDelay + 250);
      await page.waitForLoadState("networkidle");
      const settled = await page.locator("body").evaluate(read);
      const problems = [
        ...(painted.painted! > budgetMillis ? [`over ${budgetMillis} ms`] : []),
        ...(settled.skeleton ? ["showed a skeleton"] : []),
        ...(settled.blank ? ["showed an empty page"] : []),
        ...(![...hovered, ...requests].includes(tab.data) ? [`didn't ask for ${tab.data}`] : []),
        ...(hover && requests.includes(tab.data) ? [`asked for ${tab.data} twice`] : []),
        ...(Math.abs(painted.scrollY - scrollY) > 1
          ? [`scrolled to ${painted.scrollY}, was at ${scrollY}`]
          : []),
      ];
      rows.push({ step, what: "rows", millis: painted.painted, problems });
    };

    await first(tabs.openNow);
    await again(tabs.inbox, { hover: true });
    for (let round = 0; round < 2; round++) {
      await again(tabs.openNow);
      await again(tabs.inbox);
    }
    await again(tabs.openNow);
    await again(tabs.inbox);
    await page.mouse.wheel(0, 600);
    await page.waitForFunction("window.scrollY === 600");
    await again(tabs.openNow);
    await again(tabs.inbox, { scrollY: 600 });

    await again(tabs.openNow);
    api.savedElsewhere = true;
    await again(tabs.inbox, { scrollY: 600 });
    const arrived = await page
      .locator("[data-slot=link-row]", { hasText: elsewhere.title })
      .first()
      .waitFor({ timeout: apiDelay + 5000 })
      .then(
        () => true,
        () => false,
      );
    rows.push({
      step: "saved elsewhere: Inbox",
      what: "the new link",
      millis: null,
      problems: arrived ? [] : ["a link saved on another device never showed"],
    });

    for (const error of errors) {
      rows.push({ step: "page error", what: error, millis: null, problems: ["page error"] });
    }
    await context.close();
  }
  return rows;
};

const attempts = measuring ? 1 : 3;

const main = async (appDir: string) => {
  const server = await PreviewServer.serve(appDir, port);
  let browser: Browser | undefined;
  let rows: ReadonlyArray<Row> = [];
  try {
    browser = await chromium.launch();
    for (let attempt = 1; attempt <= attempts; attempt++) {
      rows = await walk(browser);
      if (rows.every((row) => row.problems.length === 0)) break;
      if (attempt < attempts) console.log(`Walk ${attempt} had problems, walking again.`);
    }
  } finally {
    await browser?.close();
    if (server?.pid !== undefined) process.kill(-server.pid, "SIGTERM");
  }

  const conditions = [
    `cpu ×${cpu}`,
    `api ${apiDelay} ms`,
    `${slowNetwork ? "throttled" : "local"} network`,
  ].join(", ");
  console.log(`Tab switches on the built app (${conditions}):\n`);
  for (const row of rows) {
    const millis = row.millis === null ? "" : `${row.millis.toFixed(0).padStart(5)} ms`;
    const problems = row.problems.length === 0 ? "" : `  ✗ ${row.problems.join(", ")}`;
    console.log(`${row.step.padEnd(24)} ${row.what.padEnd(30)} ${millis}${problems}`);
  }
  const failed = rows.filter((row) => row.problems.length > 0);
  if (failed.length === 0) console.log("\nTab switch check passed.");
  else if (measuring) console.log(`\n${failed.length} over the budget (measurement only).`);
  else {
    console.error(`\n${failed.length} tab switch problem(s).`);
    process.exitCode = 1;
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
