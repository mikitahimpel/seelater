import { type ChildProcess, spawn } from "node:child_process";
import * as Crypto from "node:crypto";
import * as Fs from "node:fs";
import * as Http from "node:http";
import * as Os from "node:os";
import * as Path from "node:path";
import { type Browser, chromium, type Page } from "playwright";
import * as CheckClock from "../fixtures/check-clock.ts";
import * as Fixtures from "../fixtures/layout-fixtures.ts";
import * as PreviewImages from "../fixtures/preview-images.ts";

const apiPort = Number(process.env["SEELATER_SCREENSHOTS_API_PORT"] ?? 8797);
const webPort = Number(process.env["SEELATER_SCREENSHOTS_WEB_PORT"] ?? 5179);
const apiUrl = `http://localhost:${apiPort}`;
const webUrl = `http://localhost:${webPort}`;

const screenshotInvite = Crypto.randomBytes(32).toString("base64url");

const viewports = [
  { name: "desktop", width: 1440, height: 900 },
  { name: "phone", width: 390, height: 844 },
] as const;
const themes = ["dark", "light"] as const;

interface View {
  readonly name: string;
  readonly path: string;
  readonly signedIn: boolean;
  readonly prepare: (page: Page) => Promise<void>;
  readonly maxHeight?: number;
  readonly empty?: boolean;
  readonly recentSearches?: boolean;
  readonly fixtures?: boolean;
  readonly tabs?: Fixtures.TabsScene;
  readonly window?: boolean;
  readonly clip?: string;
}

const views: ReadonlyArray<View> = [
  {
    name: "inbox",
    path: "/links",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.keyboard.press("ArrowDown");
      await page.keyboard.press("ArrowDown");
      await page.locator("[data-slot=media-row-actions]").waitFor();
    },
  },
  {
    name: "open-now",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "default",
    prepare: (page) => page.locator("[data-section]").first().waitFor(),
  },
  {
    name: "open-now-undo",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "default",
    prepare: async (page) => {
      await page.locator("[data-section]").first().waitFor();
      await page.keyboard.press("ArrowDown");
      await page.keyboard.press("e");
      await page.locator("[data-slot=toast-action]").waitFor();
    },
  },
  {
    name: "open-now-many",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "many",
    prepare: (page) => page.locator("[data-section]").first().waitFor(),
  },
  {
    name: "open-now-topics",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "many",
    prepare: async (page) => {
      await page.locator("[data-section]").first().waitFor();
      // The Group by control on Open now: Device, then Topic.
      await page.locator("[data-slot=segmented-control] [role=radio]").nth(1).click();
      await page.locator("[data-section^='topic:']").first().waitFor();
    },
  },
  {
    name: "open-now-silent-device",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "silent",
    prepare: (page) => page.locator("[data-slot=silent-device]").waitFor(),
  },
  {
    name: "open-now-two-devices",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "two",
    prepare: (page) => page.locator("[data-section]").first().waitFor(),
  },
  {
    name: "open-now-selected",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "default",
    prepare: async (page) => {
      await page
        .locator("[data-tab]")
        .nth(1)
        .click({ position: { x: 4, y: 4 } });
      await page.locator("[data-state=selected] [data-action=copy]").waitFor();
    },
  },
  {
    name: "open-now-picking",
    path: "/open-now",
    signedIn: true,
    fixtures: true,
    tabs: "default",
    prepare: async (page) => {
      await page.locator("[data-action=pick]").click();
      await page.locator("[data-tab] [role=checkbox]").nth(1).click();
      await page.locator("[data-tab] [role=checkbox]").nth(3).click();
      await page.locator("[data-action=save-picked]").waitFor();
    },
  },
  {
    name: "header",
    path: "/links",
    signedIn: true,
    clip: "[data-slot=app-bar]",
    prepare: (page) => page.locator("[data-slot=link-day]").first().waitFor(),
  },
  {
    name: "header-focused",
    path: "/links",
    signedIn: true,
    clip: "[data-slot=app-bar]",
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.locator("[data-slot=search-box] [role=combobox]").focus();
    },
  },
  {
    name: "account-menu",
    path: "/links",
    signedIn: true,
    fixtures: true,
    window: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.locator("[data-test=account-menu]").click();
      await page.locator("[data-test=account-name]").waitFor();
    },
  },
  {
    name: "inbox-search",
    path: "/links",
    signedIn: true,
    prepare: async (page) => {
      await page.locator("[data-slot=search-box] [role=combobox]").fill("economics");
      await page.locator("[data-slot=search-results] [data-slot=link-row]").first().waitFor();
    },
  },
  {
    name: "inbox-search-recent",
    path: "/links",
    signedIn: true,
    fixtures: true,
    recentSearches: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.locator("[data-slot=search-box] [role=combobox]").focus();
      await page.locator("[data-recent]").first().waitFor();
    },
  },
  {
    name: "today",
    path: "/today",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-slot=today-picks] [data-slot=link-row]").first().waitFor();
      await page.locator("[data-slot=claude-card]").waitFor();
    },
  },
  {
    name: "today-empty",
    path: "/today",
    signedIn: true,
    empty: true,
    prepare: async (page) => {
      await page.locator("[data-slot=today-empty]").waitFor();
    },
  },
  {
    name: "inbox-search-home",
    path: "/links",
    signedIn: true,
    fixtures: true,
    recentSearches: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.locator("[data-slot=search-box] [role=combobox]").focus();
      await page.locator("[data-topic]").first().waitFor();
    },
  },
  {
    name: "command-bar",
    path: "/links",
    signedIn: true,
    fixtures: true,
    recentSearches: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      await page.keyboard.press("Control+k");
      const field = page.locator("input[data-slot=command-input]");
      await field.fill("effect");
      await page.locator("[data-command=link]").first().waitFor();
    },
  },
  {
    name: "inbox-link-new",
    path: "/links",
    signedIn: true,
    fixtures: true,
    window: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      const field = page.locator("[data-slot=search-box] [role=combobox]");
      await field.fill("https://example.com/new-article");
      await page.locator("[data-link=save]").waitFor();
    },
  },
  {
    name: "inbox-link-saved",
    path: "/links",
    signedIn: true,
    fixtures: true,
    window: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-day]").first().waitFor();
      const field = page.locator("[data-slot=search-box] [role=combobox]");
      await field.fill("https://example.com/economics/rates");
      await page.locator("[data-link=saved]").waitFor();
      // The line ends in "…" while the link is looked up, in every language.
      await page.locator("[data-slot=saved-line]").filter({ hasNotText: "…" }).waitFor();
    },
  },
  {
    name: "save",
    path: "/save?url=https://example.com/economics/rates",
    signedIn: true,
    prepare: (page) => page.locator("[data-slot=saved-link]").waitFor(),
  },
  ...(
    [
      ["link-youtube", Fixtures.youtubeLinkId],
      ["link-article", Fixtures.articleLinkId],
      ["link-cover", Fixtures.coverLinkId],
      ["link-short", Fixtures.shapeLinkIds.short],
      ["link-tall-image", Fixtures.shapeLinkIds.tall],
    ] as const
  ).map(([name, id]) => ({
    name,
    path: `/links/${id}`,
    signedIn: true,
    fixtures: true,
    window: true,
    prepare: async (page: Page) => {
      await page.locator("[data-slot=link-details] h1").waitFor();
      await page.waitForFunction(
        "[...document.querySelectorAll('[data-slot=link-details] img')].every((img) => img.complete)",
      );
    },
  })),
  ...(Object.entries(Fixtures.postLinkIds) as ReadonlyArray<[string, string]>).map(
    ([kind, id]) => ({
      name: `post-${kind}`,
      path: `/links/${id}`,
      signedIn: true,
      fixtures: true,
      window: true,
      prepare: async (page: Page) => {
        await page.locator("[data-slot=post], [data-slot=post-unavailable]").waitFor();
        await page.waitForFunction(
          "[...document.querySelectorAll('[data-slot=link-details] img')].every((img) => img.complete)",
        );
      },
    }),
  ),
  {
    name: "inbox-posts",
    path: "/links",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-slot=link-row][data-post]").first().waitFor();
      await page.locator("[data-slot=link-row] [data-fit=contain]").first().waitFor();
    },
  },
  {
    name: "post-lightbox",
    path: `/links/${Fixtures.postLinkIds.photos}`,
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-slot=post-photo]").nth(1).click();
      await page.locator("[data-slot=post-lightbox-photo]").waitFor();
    },
  },
  {
    name: "settings",
    path: "/settings",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-section=developer]").waitFor(),
  },
  {
    name: "settings-account",
    path: "/settings/account",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-test=security] [data-test=passkey]").first().waitFor(),
  },
  {
    name: "settings-devices",
    path: "/settings/devices",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-source]").first().waitFor();
      await page.locator("[data-test=device]").first().waitFor();
    },
  },
  {
    name: "settings-devices-silent",
    path: "/settings/devices",
    signedIn: true,
    fixtures: true,
    tabs: "silent",
    prepare: (page) => page.locator("[data-test=device-silent]").waitFor(),
  },
  {
    name: "settings-members",
    path: "/settings/members",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-test=member]").first().waitFor(),
  },
  {
    name: "settings-developer",
    path: "/settings/developer",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-test=token]").first().waitFor(),
  },
  {
    name: "settings-iphone",
    path: "/settings/devices?guide=iphone",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-guide=iphone] [data-action=create]").click();
      await page.locator("[data-test=waiting]").waitFor();
    },
  },
  {
    name: "settings-extension",
    path: "/settings/devices?guide=extension",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-guide=extension]").waitFor(),
  },
  {
    name: "settings-mac",
    path: "/settings/devices?guide=mac",
    signedIn: true,
    fixtures: true,
    prepare: async (page) => {
      await page.locator("[data-guide=mac] [data-action=create]").click();
      await page.locator("[data-test=waiting]").waitFor();
    },
  },
  {
    name: "settings-claude",
    path: "/settings/devices?guide=claude",
    signedIn: true,
    fixtures: true,
    prepare: (page) => page.locator("[data-guide=claude] [data-test=waiting]").waitFor(),
  },
  {
    name: "connect-extension-approve",
    path: `/connect/extension?code=${"c".repeat(43)}`,
    signedIn: true,
    prepare: (page) => page.locator("[data-action=approve]").waitFor(),
  },
  {
    name: "inbox-empty",
    path: "/links",
    signedIn: true,
    empty: true,
    prepare: (page) => page.locator("[data-slot=start-saving]").waitFor(),
  },
  {
    name: "open-now-empty",
    path: "/open-now",
    signedIn: true,
    empty: true,
    prepare: (page) => page.locator("[data-slot=start-saving]").waitFor(),
  },
  {
    name: "settings-empty",
    path: "/settings/devices",
    signedIn: true,
    empty: true,
    prepare: async (page) => {
      await page.locator("[data-source]").first().waitFor();
      await page.locator("[data-test=no-devices]").waitFor();
    },
  },
  {
    name: "login",
    path: "/login",
    signedIn: false,
    prepare: (page) => page.locator("[data-test=google]").waitFor(),
  },
  {
    name: "invite",
    path: `/invite/${screenshotInvite}`,
    signedIn: false,
    prepare: (page) => page.locator("[data-test=invite][data-state=open]").waitFor(),
  },
  {
    name: "settings-security",
    path: "/settings/account",
    signedIn: true,
    clip: "[data-test=security]",
    prepare: (page) => page.locator("[data-test=security] [data-test=passkey]").first().waitFor(),
  },
  {
    name: "ui",
    path: "/_ui",
    signedIn: false,
    maxHeight: Number.POSITIVE_INFINITY,
    prepare: (page) => page.locator("h1").first().waitFor(),
  },
];

// node:http keeps the script off the `fetch` global, which oxlint reserves for platform packages.
const call = (method: string, url: string, body?: unknown): Promise<number> =>
  new Promise((resolve, reject) => {
    const payload = body === undefined ? undefined : JSON.stringify(body);
    const headers = payload === undefined ? {} : { "content-type": "application/json" };
    const req = Http.request(url, { method, headers }, (res) => {
      res.resume();
      res.on("end", () => resolve(res.statusCode ?? 0));
    });
    req.on("error", reject);
    req.end(payload);
  });

const children: Array<ChildProcess> = [];
const start = (name: string, command: string, args: Array<string>, cwd: string, env = {}) => {
  const child = spawn(command, args, {
    cwd,
    env: { ...process.env, ...env },
    detached: true,
    stdio: ["ignore", "pipe", "pipe"],
  });
  let output = "";
  child.stdout?.on("data", (chunk: Buffer) => (output += chunk.toString()));
  child.stderr?.on("data", (chunk: Buffer) => (output += chunk.toString()));
  children.push(child);
  return { child, output: () => `${name}:\n${output}` };
};

const stopAll = async () => {
  await Promise.all(
    children.map(async (child) => {
      if (child.pid === undefined || child.exitCode !== null) return;
      const exited = new Promise((resolve) => child.once("exit", resolve));
      process.kill(-child.pid, "SIGINT");
      const timer = setTimeout(() => process.kill(-child.pid!, "SIGKILL"), 10_000);
      await exited;
      clearTimeout(timer);
    }),
  );
};

const waitFor = async (what: string, url: string, logs: () => string, timeoutMs = 120_000) => {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if ((await call("GET", url).catch(() => 0)) === 200) return;
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error(`timed out waiting for ${what}\n${logs()}`);
};

const scrollWidth = "document.documentElement.scrollWidth";
const scrollHeight = "document.documentElement.scrollHeight";
const defaultMaxHeight = 2000;
const unnamedButtons = `[...document.querySelectorAll('button, [role=button], a[href]')]
  .filter((el) => el.getClientRects().length > 0)
  .filter((el) => !(el.getAttribute('aria-label') || '').trim()
    && !(el.getAttribute('aria-labelledby') || '').trim()
    && !(el.textContent || '').trim()
    && !(el.getAttribute('title') || '').trim())
  .map((el) => el.outerHTML.slice(0, 160))`;

const emptyAnswers: Readonly<Record<string, unknown>> = {
  "/api/links": { items: [], nextCursor: null },
  "/api/tabs": { devices: [] },
  "/api/devices": [],
  "/api/devices/activity": [],
  "/api/tokens": [],
};

const answerEmpty = (page: Page) =>
  page.route("**/api/**", (route) => {
    const answer = emptyAnswers[new URL(route.request().url()).pathname];
    return route.request().method() === "GET" && answer !== undefined
      ? route.fulfill({ json: answer })
      : route.fallback();
  });

const answerFixtures = (page: Page, tabs: Fixtures.TabsScene | undefined) => {
  const fixtures = Fixtures.seeded(CheckClock.now(), tabs === undefined ? {} : { tabs });
  return page.route("**/api/**", (route) => {
    const url = new URL(route.request().url());
    const path = url.pathname.replace(/^\/api/, "");
    const answer =
      route.request().method() === "GET" &&
      (path.startsWith("/links") ||
        path === "/spaces" ||
        path === "/devices" ||
        path === "/devices/activity" ||
        path === "/connect/info" ||
        path === "/digest/latest" ||
        path === "/tokens" ||
        path === "/members/me" ||
        path === "/members" ||
        path === "/invites" ||
        (path === "/tabs" && tabs !== undefined))
        ? fixtures.answer("GET", url)
        : undefined;
    return answer === undefined ? route.fallback() : route.fulfill({ json: answer });
  });
};

const capture = async (
  browser: Browser,
  sessionToken: string,
  outDir: string,
): Promise<Array<string>> => {
  const problems: Array<string> = [];
  for (const theme of themes) {
    for (const viewport of viewports) {
      const options = {
        viewport: { width: viewport.width, height: viewport.height },
        colorScheme: theme,
        deviceScaleFactor: 1,
        reducedMotion: "reduce",
      } as const;
      const synthetic = await CheckClock.newContext(browser, options);
      const seeded = await browser.newContext({
        ...options,
        ...(CheckClock.locale === undefined ? {} : { locale: CheckClock.locale }),
      });
      for (const view of views.filter(wanted)) {
        const onChecksClock = view.fixtures === true || view.empty === true;
        const context = onChecksClock ? synthetic : seeded;
        await context.clearCookies();
        if (view.signedIn) {
          await context.addCookies([
            { name: "stash_session", value: sessionToken, domain: "localhost", path: "/" },
          ]);
        }
        const page = await context.newPage();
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
        if (view.empty) await answerEmpty(page);
        if (view.fixtures) await answerFixtures(page, view.tabs);
        const [key, value] = Fixtures.recentSearches(CheckClock.now());
        await page.addInitScript(
          view.recentSearches
            ? `localStorage.setItem(${JSON.stringify(key)}, ${JSON.stringify(value)})`
            : `localStorage.removeItem(${JSON.stringify(key)})`,
        );
        await page.goto(`${webUrl}${view.path}`);
        await view.prepare(page).catch(async (error: unknown) => {
          const failed = Path.join(Os.tmpdir(), `stash-${view.name}-failed.png`);
          await page.screenshot({ path: failed, fullPage: true });
          throw new Error(`${view.path} never got ready (see ${failed})`, { cause: error });
        });
        await page.waitForLoadState("networkidle");
        await page.evaluate("document.fonts.ready");
        const file = `${view.name}-${theme}-${viewport.name}.png`;

        const width = (await page.evaluate(scrollWidth)) as number;
        if (width > viewport.width) {
          problems.push(`${file}: scrollWidth ${width} > ${viewport.width}`);
        }
        const unnamed = (await page.evaluate(unnamedButtons)) as Array<string>;
        for (const html of unnamed) problems.push(`${file}: control without a name: ${html}`);

        const height = view.window
          ? viewport.height
          : Math.min(
              (await page.evaluate(scrollHeight)) as number,
              view.maxHeight ?? defaultMaxHeight,
            );
        await page.setViewportSize({ width: viewport.width, height });
        if (view.clip === undefined) await page.screenshot({ path: Path.join(outDir, file) });
        else await page.locator(view.clip).screenshot({ path: Path.join(outDir, file) });
        await page.setViewportSize({ width: viewport.width, height: viewport.height });
        console.log(`✓ ${file}`);
        await page.close();
      }
      await synthetic.close();
      await seeded.close();
    }
  }
  return problems;
};

const only = (process.env["SEELATER_SCREENSHOTS_VIEWS"] ?? "")
  .split(",")
  .filter((name) => name !== "");
const wanted = (view: View) =>
  only.length === 0 || only.some((prefix) => view.name.startsWith(prefix));

const main = async (appDir: string) => {
  const repoRoot = Path.resolve(appDir, "../..");
  const outDir = process.env["SEELATER_SCREENSHOTS_DIR"] ?? Path.join(repoRoot, "docs/screenshots");
  const alchemyEnv: Record<string, string | undefined> = {
    SEELATER_API_PORT: String(apiPort),
    SEELATER_MCP_PORT: String(apiPort + 1),
    SEELATER_WEB_PORT: String(apiPort + 2),
    STASH_WEB_ORIGIN: webUrl,
    GOOGLE_CLIENT_ID: "synthetic-google-client-id",
    GOOGLE_CLIENT_SECRET: "synthetic-google-client-secret",
  };
  for (const key of Object.keys(process.env)) {
    if (key.startsWith("CLOUDFLARE_")) alchemyEnv[key] = undefined;
  }
  const up = (url: string) =>
    call("GET", url).then(
      (status) => status === 200,
      () => false,
    );
  if (!(await up(`${apiUrl}/health`))) {
    const api = start(
      "alchemy dev",
      "node_modules/.bin/alchemy",
      ["dev", "--stage", "screenshots"],
      repoRoot,
      alchemyEnv,
    );
    await waitFor("the api", `${apiUrl}/health`, api.output);
  }
  if (!(await up(`${webUrl}/login`))) {
    const web = start(
      "vite",
      "node_modules/.bin/vite",
      ["--host", "0.0.0.0", "--port", String(webPort), "--strictPort"],
      appDir,
      { SEELATER_DEV_API_URL: apiUrl },
    );
    await waitFor("the web dev server", `${webUrl}/login`, web.output);
  }

  if ((await call("POST", `${apiUrl}/_smoke/seed`)) !== 201) throw new Error("seeding failed");
  const sessionToken = Crypto.randomBytes(32).toString("base64url");
  const hash = Crypto.createHash("sha256").update(sessionToken).digest("hex");
  if ((await call("POST", `${apiUrl}/_smoke/session`, { hash })) !== 201) {
    throw new Error("seeding the session failed");
  }

  const inviteHash = Crypto.createHash("sha256").update(screenshotInvite).digest("hex");
  if ((await call("POST", `${apiUrl}/_smoke/invite`, { hash: inviteHash })) !== 201) {
    throw new Error("seeding the invite failed");
  }
  if ((await call("POST", `${apiUrl}/_smoke/sign-in-methods`)) !== 201) {
    throw new Error("seeding the sign-in methods failed");
  }

  Fs.mkdirSync(outDir, { recursive: true });
  const browser = await chromium.launch();
  try {
    const problems = await capture(browser, sessionToken, outDir);
    if (problems.length > 0) {
      console.error(problems.join("\n"));
      process.exitCode = 1;
    }
  } finally {
    await browser.close();
  }
};

export const run = async (appDir: string): Promise<void> => {
  try {
    await main(appDir);
  } catch (error) {
    console.error(error);
    process.exitCode = 1;
  } finally {
    await stopAll();
  }
};
