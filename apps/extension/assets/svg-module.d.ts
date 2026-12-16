declare module "*.svg" {
  const url: string;
  export default url;
}

interface ImportMetaEnv {
  readonly STASH_WEB_ORIGIN?: string;
  readonly BROWSER: string;
}
interface ImportMeta {
  readonly env: ImportMetaEnv;
}
