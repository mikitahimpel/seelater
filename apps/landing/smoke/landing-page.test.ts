// Checks the landing's own files: the links it promises, the App Store placeholder, its images, and
// that it loads nothing (no tracker, no other origin) beyond its own files. Scripts are allowed,
// but only modules bundled from this app.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";

const appRoot = new URL("../", import.meta.url);
const html = readFileSync(new URL("index.html", appRoot), "utf8");
const css = readFileSync(new URL("src/landing.css", appRoot), "utf8");
const sources = readdirSync(new URL("src/", appRoot))
  .filter((name) => name.endsWith(".ts"))
  .map((name) => readFileSync(new URL(`src/${name}`, appRoot), "utf8"));

const SIGN_IN = "https://app.seelater.link";
const TRACKERS = /googletagmanager|google-analytics|plausible|umami|segment|cloudflareinsights/i;

const attributes = (name: string): Array<string> =>
  [...html.matchAll(new RegExp(`\\s${name}="([^"]*)"`, "g"))].map((match) => match[1] ?? "");

describe("landing page", () => {
  it("names the product SeeLater and never Stash", () => {
    expect(html).toContain("SeeLater");
    expect(html).not.toMatch(/stash/i);
  });

  it("links every Open SeeLater to the web app", () => {
    const links = [...html.matchAll(/<a[^>]*href="([^"]*)"[^>]*>\s*Open SeeLater\s*</g)];
    expect(links.length).toBeGreaterThan(0);
    for (const [, href] of links) expect(href).toBe(SIGN_IN);
  });

  it("shows the App Store as coming, never as a link", () => {
    expect(html).toContain("Coming to the App Store");
    expect(html).not.toMatch(/apps\.apple\.com|itunes\.apple\.com/);
    const placeholders = [...html.matchAll(/<(\w+)[^>]*button-pending[^>]*>/g)];
    expect(placeholders.length).toBeGreaterThan(0);
    for (const [element, tagName] of placeholders) {
      expect(tagName).toBe("span");
      expect(element).not.toContain("href");
    }
  });

  it("ships only its own scripts, and no tracking", () => {
    const scripts = [...html.matchAll(/<script\b[^>]*>/gi)].map(([tag]) => tag);
    expect(scripts.length).toBeGreaterThan(0);
    for (const tag of scripts) {
      expect(tag).toMatch(/type="module"/);
      expect(tag).toMatch(/src="\/src\/[\w-]+\.ts"/);
    }
    expect(html).not.toMatch(/<script\b(?![^>]*\ssrc=)/i);
    for (const value of [...attributes("src"), ...attributes("href")]) {
      expect(value).not.toMatch(TRACKERS);
    }
  });

  it("keeps its scripts free of cookies, other origins and network calls", () => {
    expect(sources.length).toBeGreaterThan(0);
    for (const source of sources) {
      expect(source).not.toMatch(/document\.cookie/);
      expect(source).not.toMatch(/https?:\/\//);
      expect(source).not.toMatch(/\bfetch\(|XMLHttpRequest|sendBeacon|WebSocket/);
      expect(source).not.toMatch(TRACKERS);
    }
  });

  it("loads files only from its own origin", () => {
    const loaded = [...attributes("src"), ...attributes("srcset")];
    const stylesheets = [...html.matchAll(/<link[^>]*rel="stylesheet"[^>]*href="([^"]*)"/g)].map(
      (match) => match[1] ?? "",
    );
    for (const path of [...loaded, ...stylesheets]) expect(path).toMatch(/^\/[^/]/);
    expect(css).not.toMatch(/url\(\s*["']?https?:/);
    expect(css).not.toMatch(/@import\s+["']?https?:/);
  });

  it("has every image it names", () => {
    const images = [...attributes("src"), ...attributes("srcset")].filter(
      (path) => path.startsWith("/screens/") || path.startsWith("/covers/"),
    );
    expect(images.length).toBeGreaterThan(0);
    for (const path of images) expect(existsSync(new URL(`public${path}`, appRoot))).toBe(true);
  });

  it("describes every image", () => {
    const imgs = [...html.matchAll(/<img[^>]*>/g)].map(([tag]) => tag);
    for (const img of imgs) {
      // A link's cover is decoration beside its title: empty alt and hidden from readers.
      if (img.includes("/covers/")) expect(img).toMatch(/\salt=""[^>]*aria-hidden="true"/);
      else expect(img).toMatch(/\salt="[^"]+"/);
    }
  });

  it("draws light only from the well: no gradient wallpaper, no glowing borders", () => {
    // A gradient is allowed inside the well and its core; never as a page or section background.
    expect(css).not.toMatch(/(?:body|html|\.section|\.hero|\.closing)\s*\{[^}]*gradient/);
    expect(css).not.toMatch(/border[^;]*gradient/);
    expect(css).not.toMatch(/background-clip:\s*text/);
  });

  it("answers reduced motion with still frames", () => {
    expect(css).toMatch(/@media \(prefers-reduced-motion: reduce\)/);
    expect(readFileSync(new URL("src/main.ts", appRoot), "utf8")).toContain(
      "prefers-reduced-motion",
    );
  });
});
