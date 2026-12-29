import { defineComponent, Fragment, h, type PropType, type VNode } from "vue";
import type * as Catalogs from "./catalogs.ts";
import { useI18n } from "./i18n.ts";
import type * as Translator from "./translator.ts";

// Private-use characters around a slot's name: a message never contains them, so splitting on
// them finds exactly the places the slots go.
const open = "";
const close = "";

export type Part = { readonly text: string } | { readonly slot: string };

/** A message split into text and the named places its slots fill, in order. */
export const parts = (
  translator: Translator.Translator,
  key: Catalogs.MessageKey,
  slots: ReadonlyArray<string>,
  values: Translator.Values = {},
): ReadonlyArray<Part> => {
  const marked = Object.fromEntries(slots.map((name) => [name, `${open}${name}${close}`]));
  const text = translator.t(key, { ...values, ...marked });
  return text.split(open).flatMap((piece, index): Array<Part> => {
    if (index === 0) return piece === "" ? [] : [{ text: piece }];
    const [name = "", rest = ""] = piece.split(close);
    return [{ slot: name }, ...(rest === "" ? [] : [{ text: rest }])];
  });
};

/**
 * One message with markup in it: `{name}` in the message is filled by the slot `#name`, so a
 * sentence with a highlighted word stays whole in the catalog for every language.
 */
export default defineComponent({
  name: "I18nText",
  props: {
    message: { type: String as PropType<Catalogs.MessageKey>, required: true },
    values: { type: Object as PropType<Translator.Values>, default: () => ({}) },
  },
  setup(props, { slots }) {
    const i18n = useI18n();
    return (): VNode =>
      h(
        Fragment,
        parts(i18n, props.message, Object.keys(slots), props.values).map((part) =>
          "text" in part ? part.text : (slots[part.slot]?.() ?? []),
        ),
      );
  },
});
