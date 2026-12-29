import * as Tokens from "./design-tokens.ts";

const prefix = "--sl";

const declaration = (name: string, value: string): string => `  ${prefix}-${name}: ${value};`;

const colorBlock = (scheme: Tokens.Scheme): Array<string> => [
  `  color-scheme: ${scheme};`,
  ...Object.entries(Tokens.colors).map(([name, value]) =>
    declaration(`color-${name}`, value[scheme]),
  ),
];

const textBlock = (name: string, style: Tokens.TextStyle): Array<string> => [
  declaration(`text-${name}-size`, style.size),
  declaration(`text-${name}-line`, style.line),
  declaration(`text-${name}-weight`, style.weight),
];

const roleBlock = (device: "desktop" | "phone"): Array<string> =>
  Object.entries(Tokens.textRoles).flatMap(([name, role]) => textBlock(name, role[device]));

const rule = (selector: string, lines: ReadonlyArray<string>): string =>
  `${selector} {\n${lines.join("\n")}\n}`;

const indent = (block: string): string =>
  block
    .split("\n")
    .map((line) => `  ${line}`)
    .join("\n");

export const render = (): string => {
  const shared = [
    ...Object.entries(Tokens.radii).map(([name, value]) => declaration(`radius-${name}`, value)),
    ...Object.entries(Tokens.space).map(([name, value]) => declaration(`space-${name}`, value)),
    ...Object.entries(Tokens.fonts).map(([name, value]) => declaration(`font-${name}`, value)),
    ...Object.entries(Tokens.textStyles).flatMap(([name, style]) => textBlock(name, style)),
    ...roleBlock("desktop"),
    ...Object.entries(Tokens.motion).map(([name, value]) => declaration(name, value)),
  ];
  return [
    "/* Written by scripts/write-css.ts from src/design-tokens.ts. Do not edit. */",
    '/* Light by default; dark when <html data-theme="dark">, or with no data-theme when the system\n' +
      "   is dark (a page whose script never ran). */",
    rule(":root", [...colorBlock("light"), ...shared]),
    rule(':root[data-theme="dark"]', colorBlock("dark")),
    `@media (prefers-color-scheme: dark) {\n${indent(rule(":root:not([data-theme])", colorBlock("dark")))}\n}`,
    `@media (max-width: ${Tokens.phoneMaxWidth}) {\n${indent(rule(":root", roleBlock("phone")))}\n}`,
    "",
  ].join("\n\n");
};
