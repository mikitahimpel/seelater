export const controlBase =
  "relative hit-area inline-flex shrink-0 items-center justify-center whitespace-nowrap rounded-control border text-label transition-[background,box-shadow,color,transform] disabled:pointer-events-none disabled:opacity-50 aria-disabled:pointer-events-none aria-disabled:opacity-50 [&_svg]:pointer-events-none [&_svg]:shrink-0 [&_svg:not([class*='size-'])]:size-4";

export const controlSurfaces = {
  raised: "tactile-raised",
  primary: "tactile-primary",
  sunken: "tactile-sunken text-foreground",
  ghost: "border-transparent text-muted-foreground hover:bg-accent hover:text-foreground",
} as const;
export type ControlSurface = keyof typeof controlSurfaces;

export const controlSizes = {
  sm: "h-control-sm gap-1.5 px-3",
  md: "h-control-md gap-2 px-3",
  lg: "h-control-lg gap-2 px-4",
} as const;
export type ControlSize = keyof typeof controlSizes;

export const controlIconSizes = {
  sm: "size-control-sm",
  md: "size-control-md",
  lg: "size-control-lg",
} as const;
