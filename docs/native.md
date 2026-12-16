# Native apps (plan)

A plan, not what exists: [architecture.md](architecture.md) describes the system. When a step
lands, its part moves there and leaves this file.

## Why

On iPhone, saving needs a hand-built Shortcut ([ios-shortcut.md](ios-shortcut.md)), the home-screen
web app and Safari keep separate cookies (two sign-ins), and iPhone tabs reach Open now only through
`mac-agent` while a Mac is on. Goal: a native iPhone app with one sign-in, Stash in every share
sheet, and iPhone tabs reported by the phone.

## Decision: SwiftUI, not Effect UI

Written in Swift with SwiftUI. [Effect UI](https://ui.effect.website/) (`@effect/ui-native`) was
rejected: public preview, experimental, not on npm; renders React Native views through Fabric, not
system controls (nothing on Liquid Glass or iOS 26); its iOS swipe-back runs on the JS thread; docs
exercise Android most; share extension, Safari Web Extension, App Intents and widgets are native
targets anyway and have little memory for a React Native runtime. The Swift stays small: the server
keeps the logic and the API client is generated from the contracts. Re-check Effect UI once stable,
more likely for the web app.

## Contracts for non-TypeScript clients

`packages/contracts/api/openapi.json` is the language-neutral API description;
`packages/contracts/swift-gen` (run by `apps/codegen`) generates `packages/ios/api` from it
([architecture.md](architecture.md#swift-client)). Apple's `swift-openapi-generator` was rejected:
verbose call sites (`Operations.listLinks.Output.ok(.init(body: .json(…)))`) and no event stream.

## The iOS app

```
apps/ios/                 bin: Xcode project generated from project.yml (XcodeGen)
  App/                    @main and wiring
  ShareExtension/         entry point; hands the link to packages/ios/capture
  SafariExtension/        embeds the Safari build of apps/extension
  Intents/                the "Save to Stash" App Intent
  e2e/                    UI tests (XCUITest) that launch the built app, and no other tests
packages/ios/             lib: Swift packages, one job each
  api/                    generated from openapi.json
  auth/                   passkeys, device token in the shared Keychain
  capture/                save queue in the App Group, background upload
  links/                  Inbox and search (SwiftUI)
  open-tabs/
  ui/                     shared views on system controls and Liquid Glass
  platform/               the only package that touches UIKit and runtime services
```

Rules as in every context: `packages/ios/*` depend on `packages/ios/api` and each other, features
never know `apps/ios`, only `platform` touches runtime services. Unit tests live in each package's
`Tests/`; `apps/ios` keeps only UI tests in `e2e/` ([architecture.md](architecture.md#tests-in-apps)).
pnpm and turbo skip these folders (no `package.json`); `swift test` and `xcodebuild` run on a Mac
(no macOS CI job). Both run `pnpm codegen` first (pre-build script in `project.yml`, or a command
before `swift test`), so a Swift build needs Node and `pnpm install`.

- **Sign-in.** Native passkeys (`ASAuthorization`) with the web app's RP id, which needs an
  `apple-app-site-association` file on the web origin (Team ID from env). The app registers an `ios`
  device and keeps its token in the shared Keychain for the extensions. Google runs the web flow in
  `ASWebAuthenticationSession` with `app=ios` and a PKCE challenge; the callback leaves no web
  session but redirects to `seelater://auth/google` with a one-time code the app trades with its
  verifier for the device and token (`POST /auth/google/exchange`).
- **Saving.** The share extension queues the link in the App Group and uploads with a background
  `URLSession`, so nothing is lost offline. The App Intent reuses `capture` (Shortcuts, Spotlight,
  Action button) and replaces the hand-built Shortcut.
- **iPhone tabs.** The Safari Web Extension reports the phone's tabs, so `mac-agent` is needed only
  for Safari on the Mac. iOS runs the extension only while Safari runs; to be confirmed on a device.
- **Live updates.** `GET /events` while in the foreground.
- **UI.** System font, controls and Liquid Glass: Inbox, search, Open now, settings.

## Steps

1. Done: contracts publish `openapi.json` ([architecture.md](architecture.md#openapi-spec)).
2. Done: library code moved out of `apps/`; `pnpm check:app-tests` keeps unit tests out
   ([architecture.md](architecture.md#tests-in-apps)).
3. Done: `packages/contracts/swift-gen`, `apps/codegen`, `packages/ios/api`, conformance fixtures.
4. Written, not compiled: `apps/ios` (XcodeGen) and `packages/ios/{platform,auth,capture,ui}`:
   passkey sign-in, `ios` device token (existing `POST /devices` and `POST /tokens`), share
   extension, App Intent; the web Worker serves apple-app-site-association from `APPLE_TEAM_ID`.
   Next: a Mac builds, tests, signs and uploads to TestFlight ([apps/ios/README.md](../apps/ios/README.md)).
5. Written, not compiled: the Safari build of `apps/extension` (`build:safari`, tab sync only)
   embedded as `StashSafari`; reports the phone's tabs as its `ios` device with the app's token over
   native messaging. Next: a Mac builds it; a device shows how often iOS runs it
   ([apps/ios/README.md](../apps/ios/README.md#on-a-device-how-often-ios-runs-the-extension)).
6. Written, not compiled: `packages/ios/links` (Inbox with New and Done, search, live stream with the
   web's catch-up rule) and `packages/ios/open-tabs` (Done, Save), tabs in the app, and a `-demo`
   launch on invented data whose UI tests keep light and dark screenshots. Next: a Mac builds and
   tests it.

Steps 1-3 run anywhere; 4-6 need Xcode, an Apple Developer account and TestFlight.
