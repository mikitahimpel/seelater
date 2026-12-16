import { useForwardProps } from "reka-ui";
import { type ComputedRef, computed } from "vue";

export type ForwardedProps<T, K extends keyof T> = {
  [P in Exclude<keyof T, K> as undefined extends T[P] ? never : P]: T[P];
} & {
  [P in Exclude<keyof T, K> as undefined extends T[P] ? P : never]?: Exclude<T[P], undefined>;
};

export const useForwardedProps = <T extends object, K extends keyof T = never>(
  props: T,
  omit: ReadonlyArray<K> = [],
): ComputedRef<ForwardedProps<T, K>> => {
  const forwarded = useForwardProps(props as Record<string, unknown>);
  const omitted: ReadonlyArray<PropertyKey> = omit;
  return computed(
    () =>
      Object.fromEntries(
        Object.entries(forwarded.value).filter(
          ([key, value]) => value !== undefined && !omitted.includes(key),
        ),
      ) as ForwardedProps<T, K>,
  );
};
