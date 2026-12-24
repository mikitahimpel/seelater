export const reveal = (event: Event): void => {
  (event.target as HTMLElement).setAttribute("data-loaded", "");
};
