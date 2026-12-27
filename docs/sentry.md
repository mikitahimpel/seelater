# Crash reporting (Sentry, iPhone app)

Crashes, memory kills (watchdog terminations), app hangs and memory-pressure breadcrumbs of the
iPhone app and its Share, Safari and widget extensions, tagged `target`. Code:
`packages/ios/crash-reporting` (`SeeLaterCrashReporting`). Off without a DSN.

## What the owner creates in Sentry

1. A project of platform **Apple → iOS** (Cocoa), in the organization of your choice.
2. From the project's settings (Client Keys): the **DSN**. Store it in Proton Pass item `Sentry`,
   field `dsn`.
3. An **auth token** for dSYM upload: an organization token, or a personal token with scopes
   `project:releases` and `org:read`. Store it in item `Sentry`, field `auth_token`.
4. The **organization slug** and **project slug** (the URL: `sentry.io/organizations/<org>/projects/<project>`).
   They are not secrets; put them in your own `.env` as `SENTRY_ORG` and `SENTRY_PROJECT`. Never
   commit them.
5. Uncomment the `SENTRY_*` lines in `.env` (references in `.env.example`).

## How it behaves

- `SENTRY_DSN` is read by `xcodegen generate` into the build setting of the same name, then into
  each target's Info.plist (`SeeLaterSentryDSN`). Without it, Sentry stays off and the app is
  unchanged. `nix run .#release-ios` runs through `pp run`, so a TestFlight build has it.
- Debug builds are off. To try it from Xcode or a simulator, generate with `SENTRY_DSN` set and
  launch with `-sentry`.
- Release is `<version>+<build>` (`MARKETING_VERSION` + commit count), environment `testflight`
  (sandbox receipt), `production` or `debug`.
- Tracing, session replay, screenshots, view hierarchy, logs, metrics and `sendDefaultPii` are off.
  App hangs report from 2 s.
- `nix run .#release-ios` uploads the archive's dSYMs with `sentry-cli` when `SENTRY_AUTH_TOKEN`,
  `SENTRY_ORG` and `SENTRY_PROJECT` are set, and says it skipped otherwise. The token leaves the
  environment before `xcodebuild` and is never printed.

## Privacy

User data never leaves for Sentry. `CrashScrubber` (`beforeSend`, `beforeBreadcrumb`, tested in
`CrashScrubberTests`):

- events lose request, user, extras, transaction, fingerprint and the device name; messages and
  exception texts lose URLs, e-mails and token-like strings, and are cut at 200 characters;
- breadcrumbs survive only in the categories `app.lifecycle`, `device.event`, `device.orientation`,
  `memory.pressure` and `http`, with a short list of data keys and no message; `http` keeps only
  method and status code (no URL, host or query);
- taps, navigation, console and custom breadcrumbs are dropped.

Redaction is by pattern. Never put a title, a search query or page text in an error's message.
