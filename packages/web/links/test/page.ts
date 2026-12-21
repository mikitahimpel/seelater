import { DOMWrapper, type VueWrapper } from "@vue/test-utils";

export const page = (wrapper: VueWrapper): DOMWrapper<HTMLElement> =>
  new DOMWrapper(wrapper.element.ownerDocument.body);
