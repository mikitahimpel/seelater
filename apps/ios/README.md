# SeeLater for iPhone (apps/ios)

Composition root of the iPhone app. The code lives in Swift packages under `packages/ios/` (see
[packages/ios/CLAUDE.md](../../packages/ios/CLAUDE.md)).

```
apps/ios/
  project.yml          XcodeGen spec (.xcodeproj, Info.plists, entitlements are generated)
  App/                 @main, app delegate, AppModel, SignedInSession, SignedInView
  ShareExtension/      share sheet: reads the shared link, hands it to capture
  SafariExtension/     native handler (device token for the extension), build-web-extension.sh
  Intents/             SaveToSeeLaterIntent and the App Shortcut
  Widget/              Next to read widget
  Shared/              CaptureWiring, compiled into the app and the extensions
  e2e/                 XCUITests only (SeeLaterUITests: sign-in, SeeLaterDemoUITests: demo screens)
```

## Identifiers

Change them in `project.yml` and the Worker's `APPLE_BUNDLE_ID` together.

| What | Value |
|---|---|
| App / share / Safari / widget | `link.seelater.ios` / `.share` / `.safari` / `.widget` |
| URL scheme | `seelater` |
| App Group | `group.link.seelater.ios` |
| Keychain group | `$(AppIdentifierPrefix)link.seelater.ios.shared` |
| Associated domain | `webcredentials:app.seelater.link` (`SEELATER_HOST`) |

## Launch arguments

`-demo` starts signed in on invented links and tabs, with no server and no Keychain. Its clock
(`AppClock`) stays at 09:41 of the day, so greetings and "minutes ago" read the same in store
screenshots at any hour. Modifiers:
`-dark`, `-long-undo`, `-many` (200 links), `-empty`, `-real-search-model`, `-sign-in-demo`,
`-still` (stops the sign-in rings, needed by XCTest and agent-device), `-cover-gallery`,
`-slowNetwork <seconds>` (debug: the demo services answer late, to see loading states),
`-keep-cache` (the demo keeps its response cache between launches).

## Commands (Mac, inside `nix develop`, from the repo root)

```sh
pnpm install
pnpm codegen                                  # Swift client into packages/ios/api
swift test --package-path packages/ios/<api|platform|auth|capture|links|open-tabs|digest>
pnpm --filter @seelater/extension build:safari   # the Safari extension's web part

cd apps/ios
xcodegen generate
xcodebuild -project SeeLater.xcodeproj -scheme SeeLater \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build CODE_SIGN_IDENTITY=- build        # ad hoc signing: the App Group needs entitlements

xcodebuild -project SeeLater.xcodeproj -scheme SeeLater \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build -resultBundlePath build/SeeLaterUITests.xcresult \
  CODE_SIGN_IDENTITY=- test                                # remove the .xcresult before a second run
xcrun xcresulttool export attachments --path build/SeeLaterUITests.xcresult --output-path build/screens
```

- The scheme runs `pnpm codegen` as a pre-action; `SeeLaterSafari` runs the extension build in a
  pre-build script. Clean `apps/ios/build` after the extension's files change (`cp -R`, no delete).
- Apps hold no unit tests (`pnpm check:app-tests`): library tests go in `packages/ios/<package>/Tests`.
- `APPLE_TEAM_ID` (`pass://SeeLater/Apple/APPLE_TEAM_ID`) is needed for signing only. Never commit it.
- The Worker serves `/.well-known/apple-app-site-association` from `APPLE_TEAM_ID`
  ([docs/deploy.md](../../docs/deploy.md)); passkeys need it.

## Release

```sh
nix run .#release-ios                  # build origin/main, upload to TestFlight
nix run .#release-ios -- --no-upload   # stop at a signed .ipa
nix run .#release-ios -- <git ref>
```

[`release/ios.sh`](../../release/ios.sh) refuses an Xcode other than `xcodeVersion` in `flake.nix`
and a commit whose CI has not passed. The build number is the commit count of main; the version is
`MARKETING_VERSION` in `project.yml`. Signs with `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` when
set, else the Apple account in Xcode. Output: `apps/ios/build/releases/<build>/`.

With `SENTRY_DSN` set the build reports crashes, hangs and memory kills; with `SENTRY_AUTH_TOKEN`,
`SENTRY_ORG` and `SENTRY_PROJECT` it also uploads the dSYMs ([docs/sentry.md](../../docs/sentry.md)).

Apple Developer prerequisites: App IDs for the app and share extension (App Groups, Keychain
Sharing; the app also Associated Domains), Safari extension (Keychain Sharing), widget (App Groups),
and an App Store Connect record.

## Checked

- `e2e/SeeLaterUITests`: the built app opens on the sign-in screen.
- `e2e/SeeLaterDemoUITests`: Today, Inbox, a link's screen, Open now, search, Delete and Undo,
  space filter, Account, in light and dark, with screenshots.
- By hand, on a device: passkey and Google sign-in, share extension and App Intent saves (offline
  too), Safari tab reporting, live updates, evening reminder and widget.

## On a device: how often iOS runs the extension

Not measured yet. Watch `lastSeenAt` of the iPhone in `GET /api/tabs` while: using Safari (a new
tab reaches Open now in seconds?), leaving it in the background 10 minutes (does the 5-minute
alarm fire?), force-quitting and rebooting (last snapshot stays, not silent), reopening after an
hour. Record results in `docs/architecture.md` (Product surface, iPhone).
