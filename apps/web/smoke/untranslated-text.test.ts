import * as Fs from "node:fs";
import * as Path from "node:path";
import { parse } from "vue/compiler-sfc";
import { describe, expect, it } from "vitest";

const appDir = Path.resolve(import.meta.dirname, "..");
const manifest = JSON.parse(Fs.readFileSync(Path.join(appDir, "package.json"), "utf8")) as {
  dependencies: Record<string, string>;
};

// Packages whose templates still carry English, each until its strings move to the catalog.
const pending: ReadonlySet<string> = new Set<string>([]);

// Names that stay the same in every language.
const untranslated: ReadonlyArray<string> = [
  "SeeLater",
  "Claude",
  "Chrome",
  "Safari",
  "Firefox",
  "Zen",
  "Google",
  "iPhone",
  "iPad",
  "Mac",
  "MCP",
  "Face ID",
  "Touch ID",
];

// Attributes and kit props a person reads or hears.
const visible: ReadonlySet<string> = new Set([
  "alt",
  "aria-label",
  "aria-description",
  "aria-placeholder",
  "aria-roledescription",
  "aria-valuetext",
  "close-label",
  "description",
  "label",
  "meta",
  "phone-title",
  "placeholder",
  "retry-label",
  "subtitle",
  "summary",
  "text",
  "title",
]);

const NodeType = { element: 1, text: 2, interpolation: 5, attribute: 6, directive: 7 } as const;

interface TemplateNode {
  readonly type: number;
  readonly content?: string | { readonly content: string };
  readonly children?: ReadonlyArray<TemplateNode>;
  readonly props?: ReadonlyArray<TemplateProp>;
  readonly loc: { readonly start: { readonly line: number } };
}

interface TemplateProp {
  readonly type: number;
  readonly name: string;
  readonly value?: { readonly content: string };
  readonly arg?: { readonly content: string };
  readonly exp?: { readonly content: string };
}

const kebab = (name: string): string =>
  name.replace(/[A-Z]/g, (letter) => `-${letter}`).toLowerCase();

/** Words left once brand names, numbers and symbols are taken out. */
const isProse = (text: string): boolean => {
  const rest = untranslated.reduce((left, name) => left.replaceAll(name, " "), text);
  return /\p{L}{2,}/u.test(rest);
};

const messageKey = /^[a-z][a-zA-Z]*(?:\.[a-zA-Z]+)+$/;
const codeWord = /^[a-z][a-z0-9-]*$/;

/** A string literal inside an expression reads as English unless it is a key or a code word. */
const isProseLiteral = (literal: string): boolean =>
  isProse(literal) && !messageKey.test(literal) && !codeWord.test(literal);

const literalsOf = (expression: string): Array<string> =>
  [...expression.matchAll(/"([^"\n]*)"|'([^'\n]*)'|`([^`$\n]*)`/g)].map(
    (match) => match[1] ?? match[2] ?? match[3] ?? "",
  );

const visibleObjectValues = (expression: string): Array<string> =>
  [...expression.matchAll(/["']?([\w-]+)["']?\s*:\s*(["'`])((?:(?!\2).)*)\2/g)]
    .filter((match) => visible.has(kebab(match[1] ?? "")))
    .map((match) => match[3] ?? "");

const propFindings = (prop: TemplateProp): Array<string> => {
  if (prop.type === NodeType.attribute) {
    const value = prop.value?.content ?? "";
    return visible.has(kebab(prop.name)) && isProse(value) ? [`${prop.name}="${value}"`] : [];
  }
  if (prop.type !== NodeType.directive || prop.name !== "bind") return [];
  const expression = prop.exp?.content ?? "";
  const argument = prop.arg?.content;
  const literals =
    argument === undefined
      ? visibleObjectValues(expression)
      : visible.has(kebab(argument))
        ? literalsOf(expression)
        : [];
  return literals.filter(isProseLiteral).map((literal) => `:${argument ?? "v-bind"} "${literal}"`);
};

// `translate="no"` marks words that stay as written in every language (a command, a setting).
const untranslatable = (node: TemplateNode): boolean =>
  (node.props ?? []).some(
    (prop) =>
      prop.type === NodeType.attribute && prop.name === "translate" && prop.value?.content === "no",
  );

const nodeFindings = (node: TemplateNode): Array<string> => {
  if (node.type === NodeType.element && untranslatable(node)) return [];
  const line = node.loc.start.line;
  const here =
    node.type === NodeType.text && typeof node.content === "string" && isProse(node.content)
      ? [node.content.trim()]
      : node.type === NodeType.interpolation && typeof node.content === "object"
        ? literalsOf(node.content.content).filter(isProseLiteral)
        : node.type === NodeType.element
          ? (node.props ?? []).flatMap(propFindings)
          : [];
  return [
    ...here.map((text) => `line ${line}: ${text}`),
    ...(node.children ?? []).flatMap(nodeFindings),
  ];
};

const findings = (source: string, file: string): Array<string> => {
  const { descriptor } = parse(source, { filename: file });
  const ast = descriptor.template?.ast as TemplateNode | undefined;
  return ast === undefined ? [] : nodeFindings(ast);
};

const findingsIn = (file: string): Array<string> => findings(Fs.readFileSync(file, "utf8"), file);

const vueFiles = (dir: string): Array<string> =>
  Fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = Path.join(dir, entry.name);
    if (entry.isDirectory()) return entry.name === "ui-gallery" ? [] : vueFiles(path);
    return entry.name.endsWith(".vue") ? [path] : [];
  });

const packages = Object.keys(manifest.dependencies)
  .filter((name) => name.startsWith("@seelater/web-"))
  .map((name) => ({ name, src: Path.join(appDir, "node_modules", name, "src") }))
  .filter((pkg) => Fs.existsSync(pkg.src));

const translated = packages
  .filter((pkg) => !pending.has(pkg.name))
  .flatMap((pkg) => vueFiles(pkg.src));

describe("untranslated text", () => {
  it("tells English from brand names, keys and code", () => {
    expect(isProse("Sign out")).toBe(true);
    expect(isProse("SeeLater")).toBe(false);
    expect(isProse(" ⌘K · 12 ")).toBe(false);
    expect(isProseLiteral("shell.nav.inbox")).toBe(false);
    expect(isProseLiteral("data-test")).toBe(false);
    expect(isProseLiteral("Results")).toBe(true);
  });

  it("finds English in text, attributes, bindings and interpolations", () => {
    const sample = [
      "<template>",
      '  <nav aria-label="Main"><a :title="\'Open\'" v-bind="{ placeholder: \'Type a link\' }" />',
      '  Sign out {{ ok ? "Online" : i18n.t("shell.sync.offline") }} <b data-test="x">⌘K</b>',
      '  <code translate="no">brew install node</code>',
      "  </nav>",
      "</template>",
    ].join("\n");
    expect(findings(sample, "sample.vue")).toEqual([
      'line 2: aria-label="Main"',
      'line 2: :title "Open"',
      'line 2: :v-bind "Type a link"',
      "line 2: Sign out",
      "line 3: Online",
    ]);
  });

  it("covers the translated packages", () => {
    expect(translated.some((file) => file.endsWith("app-header.vue"))).toBe(true);
    expect(translated.some((file) => file.endsWith("login-page.vue"))).toBe(true);
  });

  it.each(translated.map((file) => [Path.relative(appDir, file), file]))(
    "%s takes every word from the catalog",
    (_, file) => {
      expect(findingsIn(file)).toEqual([]);
    },
  );

  // `it.each` refuses an empty table, and once every package is moved the list is empty.
  if (pending.size > 0) {
    it.each([...pending])("%s is still pending", (name) => {
      const pkg = packages.find((candidate) => candidate.name === name);
      expect(pkg, `${name} is not a dependency of the app`).toBeDefined();
      expect(vueFiles(pkg!.src).flatMap(findingsIn).length).toBeGreaterThan(0);
    });
  }
});
