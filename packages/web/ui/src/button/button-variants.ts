import { cva, type VariantProps } from "class-variance-authority";
import {
  controlBase,
  controlIconSizes,
  controlSizes,
  controlSurfaces,
} from "../control/control-variants";

export const buttonVariants = cva(controlBase, {
  variants: {
    variant: {
      raised: controlSurfaces.raised,
      primary: controlSurfaces.primary,
      ghost: controlSurfaces.ghost,
      secondary: controlSurfaces.raised,
      destructive: `${controlSurfaces.raised} text-destructive`,
    },
    size: {
      sm: controlSizes.sm,
      md: controlSizes.md,
      lg: controlSizes.lg,
      "icon-sm": controlIconSizes.sm,
      icon: controlIconSizes.md,
      "icon-lg": controlIconSizes.lg,
    },
  },
  defaultVariants: { variant: "raised", size: "md" },
});

export type ButtonVariants = VariantProps<typeof buttonVariants>;
