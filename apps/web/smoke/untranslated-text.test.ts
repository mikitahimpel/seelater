import * as Fs from "node:fs";
import * as Path from "node:path";
import ts from "typescript";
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

const templateFindings = (source: string, file: string): Array<string> => {
  const { descriptor } = parse(source, { filename: file });
  const ast = descriptor.template?.ast as TemplateNode | undefined;
  return ast === undefined ? [] : nodeFindings(ast);
};

// A capitalised word and at least one more word: "Marked done", "Couldn't save the link".
// Class lists, keys, tags ("NotFound") and key names ("ArrowUp") never read like this.
const sentence = /^\s*\p{Lu}\p{Ll}*(?:['’]\p{Ll}+)?[\s,:]+\p{L}{2,}/u;

// One capitalised word, for a field a person reads ("Retry"); a class list under a `title` key
// ("py-[3px]") starts lowercase.
const word = /^\s*\p{Lu}\p{Ll}/u;

// Text only a developer reads: an exception's message, a log line.
const developerCall = /^(?:new )?(?:\w+\.)*(?:\w*Error|console\.\w+|Effect\.(?:log\w*|die\w*))\b/;

const isUserText = (literal: ts.StringLiteralLike | ts.TemplateLiteralLikeNode): boolean => {
  const property = ts.isPropertyAssignment(literal.parent) ? literal.parent.name.getText() : "";
  const shown = visible.has(kebab(property.replaceAll(/["']/g, "")));
  const text = untranslated.reduce((left, name) => left.replaceAll(name, " "), literal.text);
  return sentence.test(text) || (shown && word.test(text));
};

const inDeveloperCall = (node: ts.Node): boolean => {
  const call = ts.findAncestor(
    node,
    (ancestor) => ts.isCallExpression(ancestor) || ts.isNewExpression(ancestor),
  );
  if (call === undefined) return false;
  const prefix = ts.isNewExpression(call) ? "new " : "";
  return developerCall.test(prefix + (call as ts.CallExpression).expression.getText());
};

const isLiteral = (node: ts.Node): node is ts.StringLiteralLike | ts.TemplateLiteralLikeNode =>
  ts.isStringLiteralLike(node) ||
  ts.isTemplateHead(node) ||
  ts.isTemplateMiddle(node) ||
  ts.isTemplateTail(node);

/** English a person would read, in TypeScript code; `firstLine` is the code's line in its file. */
const codeFindings = (code: string, file: string, firstLine = 1): Array<string> => {
  const source = ts.createSourceFile(file, code, ts.ScriptTarget.Latest, true);
  const found: Array<string> = [];
  const visit = (node: ts.Node): void => {
    if (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) return;
    if (ts.isLiteralTypeNode(node)) return;
    if (isLiteral(node) && isUserText(node) && !inDeveloperCall(node)) {
      const line = firstLine + source.getLineAndCharacterOfPosition(node.getStart()).line;
      found.push(`line ${line}: ${node.text.trim()}`);
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return found;
};

const scriptFindings = (source: string, file: string): Array<string> => {
  const { descriptor } = parse(source, { filename: file });
  return [descriptor.script, descriptor.scriptSetup].flatMap((block) =>
    block === null ? [] : codeFindings(block.content, file, block.loc.start.line),
  );
};

const findings = (source: string, file: string): Array<string> =>
  file.endsWith(".vue")
    ? [...templateFindings(source, file), ...scriptFindings(source, file)]
    : codeFindings(source, file);

const findingsIn = (file: string): Array<string> => findings(Fs.readFileSync(file, "utf8"), file);

// The kit's gallery is a dev page of sample content; `testing.ts` holds in-memory layers for tests.
const sourceFiles = (dir: string): Array<string> =>
  Fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = Path.join(dir, entry.name);
    if (entry.isDirectory()) return entry.name === "ui-gallery" ? [] : sourceFiles(path);
    if (entry.name === "testing.ts" || entry.name.endsWith(".d.ts")) return [];
    return /\.(?:vue|ts)$/.test(entry.name) ? [path] : [];
  });

const packages = Object.keys(manifest.dependencies)
  .filter((name) => name.startsWith("@seelater/web-"))
  .map((name) => ({ name, src: Path.join(appDir, "node_modules", name, "src") }))
  .filter((pkg) => Fs.existsSync(pkg.src));

const translated = packages
  .filter((pkg) => !pending.has(pkg.name))
  .flatMap((pkg) => sourceFiles(pkg.src));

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

  it("finds English in TypeScript and in a component's script", () => {
    const code = [
      'const toast = { title: "Marked done", label: "Retry", kind: "Updated" };',
      "const message = `Couldn't save ${title}`;",
      'const key = i18n.t("links.toast.saved");',
      'const classes = "inline-flex h-5 text-muted-foreground";',
      'const platform = { title: "iPhone / iPad" };',
      'if (error._tag === "NotFound") throw new Error("Unexpected answer from the api");',
      'console.warn("Live updates stopped");',
    ].join("\n");
    expect(findings(code, "sample.ts")).toEqual([
      "line 1: Marked done",
      "line 1: Retry",
      "line 2: Couldn't save",
    ]);
    const component = [
      '<script setup lang="ts">',
      'const empty = "Nothing saved yet";',
      "</script>",
      "<template><p>{{ empty }}</p></template>",
    ].join("\n");
    expect(findings(component, "sample.vue")).toEqual(["line 2: Nothing saved yet"]);
  });

  it("covers the translated packages", () => {
    expect(translated.some((file) => file.endsWith("app-header.vue"))).toBe(true);
    expect(translated.some((file) => file.endsWith("login-page.vue"))).toBe(true);
    expect(translated.some((file) => file.endsWith("links-atoms.ts"))).toBe(true);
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
      expect(sourceFiles(pkg!.src).flatMap(findingsIn).length).toBeGreaterThan(0);
    });
  }
});
