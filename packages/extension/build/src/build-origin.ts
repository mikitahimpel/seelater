export const envName = "STASH_WEB_ORIGIN";

export const normalize = (value: string | undefined): string => {
  const trimmed = (value ?? "").trim();
  if (!/^https?:\/\//i.test(trimmed)) return "";
  try {
    return new URL(trimmed).origin;
  } catch {
    return "";
  }
};

export const define = (env: Readonly<Record<string, string | undefined>>) => ({
  [`import.meta.env.${envName}`]: JSON.stringify(normalize(env[envName])),
});
