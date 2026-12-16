# Native apps (plan)

A plan, not what exists ([architecture.md](architecture.md)). When a step lands, its part moves there.

Goal: a native iPhone app with one sign-in, SeeLater in every share sheet, and iPhone tabs reported by
the phone (today: [ios-shortcut.md](ios-shortcut.md), tabs only through `mac-agent`).

## Decision: SwiftUI, not Effect UI

[Effect UI](https://ui.effect.website/) was rejected (experimental, React Native views, no system
controls; the extensions are native anyway), as was Apple's `swift-openapi-generator` (verbose call
sites, no event stream). The server keeps the logic; the client is generated from the contracts.

`packages/contracts/api/openapi.json` is the language-neutral API description;
`packages/contracts/swift-gen` (run by `apps/codegen`) generates `packages/ios/api`
([architecture.md](architecture.md#swift-client)).

## The iOS app

```
apps/ios/                 bin: Xcode project from project.yml (XcodeGen)
  App/ ShareExtension/ SafariExtension/ Intents/   wiring and entry points
  e2e/                    XCUITest only
packages/ios/             lib: Swift packages
  api/ (generated)  auth/ (passkeys, Keychain token)  capture/ (App Group queue, background upload)
  links/  open-tabs/  ui/ (system controls, Liquid Glass)  platform/ (only UIKit and runtime services)
```

`packages/ios/*` depend on `packages/ios/api` and each other; features never know `apps/ios`. Unit
tests live in each package's `Tests/`; `apps/ios` keeps only `e2e/`
([architecture.md](architecture.md#tests-in-apps)). pnpm and turbo skip these folders; `swift test`
and `xcodebuild` run on a Mac and run `pnpm codegen` first, so they need Node and `pnpm install`.

- Sign-in: native passkeys with the web app's RP id (needs `apple-app-site-association` on the web
  origin, Team ID from env); an `ios` device token in the shared Keychain. Google: web flow in
  `ASWebAuthenticationSession` with `app=ios` and PKCE, callback `seelater://auth/google` with a
  one-time code traded at `POST /auth/google/exchange`.
- Saving: the share extension queues in the App Group and uploads in the background; the App Intent
  reuses `capture`. iPhone tabs: the Safari Web Extension. Live updates: `GET /events`.

## Steps

1. Done: `openapi.json` ([architecture.md](architecture.md#openapi-spec)), library code out of `apps/`
   (`pnpm check:app-tests`, [architecture.md](architecture.md#tests-in-apps)), `swift-gen`,
   `apps/codegen`, `packages/ios/api`, conformance fixtures.
2. Written, not compiled: `apps/ios`, `packages/ios/{platform,auth,capture,ui}`, apple-app-site-association
   from `APPLE_TEAM_ID`. Next: a Mac builds, signs, uploads to TestFlight
   ([apps/ios/README.md](../apps/ios/README.md)).
3. Written, not compiled: the Safari build of `apps/extension` (`build:safari`) as `SeeLaterSafari`.
   Next: a device ([apps/ios/README.md](../apps/ios/README.md#on-a-device-how-often-ios-runs-the-extension)).
4. Written, not compiled: `packages/ios/links`, `packages/ios/open-tabs`, a `-demo` launch whose UI
   tests keep screenshots. Next: a Mac builds and tests it.

Step 1 runs anywhere; 2-4 need Xcode, an Apple Developer account and TestFlight.
