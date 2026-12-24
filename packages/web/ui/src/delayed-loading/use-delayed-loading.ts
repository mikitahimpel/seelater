import { onScopeDispose, readonly, ref, watch, type Ref, type WatchSource } from "vue";

export const defaultDelayMillis = 150;

export const defaultMinMillis = 300;

export const useDelayedLoading = (
  loading: WatchSource<boolean>,
  delayMillis = defaultDelayMillis,
  minMillis = defaultMinMillis,
): Readonly<Ref<boolean>> => {
  const shown = ref(false);
  let timer: ReturnType<typeof setTimeout> | undefined;
  let shownAt = 0;
  const cancel = () => {
    if (timer !== undefined) clearTimeout(timer);
    timer = undefined;
  };
  const show = () => {
    timer = undefined;
    shownAt = Date.now();
    shown.value = true;
  };
  const hide = () => {
    timer = undefined;
    shown.value = false;
  };
  watch(
    loading,
    (value) => {
      cancel();
      if (value) {
        if (!shown.value) timer = setTimeout(show, delayMillis);
      } else if (shown.value) {
        const left = minMillis - (Date.now() - shownAt);
        if (left > 0) timer = setTimeout(hide, left);
        else hide();
      }
    },
    { immediate: true },
  );
  onScopeDispose(cancel);
  return readonly(shown);
};

export const useRevealed = (skeleton: Readonly<Ref<boolean>>): Readonly<Ref<boolean>> => {
  const revealed = ref(false);
  watch(skeleton, (now, before) => {
    if (before && !now) revealed.value = true;
    else if (now) revealed.value = false;
  });
  return readonly(revealed);
};
