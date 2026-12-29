import { type ClassValue, clsx } from "clsx";
import { extendTailwindMerge } from "tailwind-merge";

const twMerge = extendTailwindMerge({
  extend: {
    theme: {
      text: ["large-title", "title", "label", "row-title", "body", "meta", "key", "chart"],
      spacing: ["control-sm", "control-md", "control-lg"],
      radius: ["control", "pill", "surface", "card", "feature"],
    },
  },
});

export const cn = (...inputs: ReadonlyArray<ClassValue>): string => twMerge(clsx(inputs));
