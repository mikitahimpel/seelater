# CLAUDE.md — packages/ios

Read the root [CLAUDE.md](../../CLAUDE.md) first. The app that composes these packages is
`apps/ios` ([README](../../apps/ios/README.md)).

Swift packages, one job each. pnpm and turbo skip them (no `package.json`); build and test on a
Mac with `swift test` and `xcodebuild` (no macOS CI job).

| Package | Module | Contents |
|---|---|---|
| `api/` | `StashAPI` | generated client (`pnpm codegen`, see its README) |
| `platform/` | `StashPlatform` | runtime services: `AppConfiguration`, `KeychainStore` / `SecretStore`, `SharedContainer`, `BackgroundTransfer`, passkey and web authenticators, `SharedItemReader`, `WebExtensionRequest`, `DeviceInfo`, `SafariView`, `Clipboard`, `PasteboardLinkDetecting`, `LinkText`, `DeviceTilt`, `TabGrouping`, `SiteIconLoader`, `SearchIntentParsing` (on-device model, with `Fake` / `Unavailable` versions) |
| `auth/` | `StashAuth` | `SignInFlow`, `GoogleSignInFlow`, `CredentialStore`, `WebExtensionConfig`, `AccountModel`, `AccountProfile`, `SignInView`, `SignInGate`, `AccountView`, `UseWithClaudeCard`, `ClaudeOnboarding` |
| `capture/` | `StashCapture` | `CaptureQueue`, `CaptureUploader`, `CaptureService`, `LinkSaving`, `AddLinkModel` / `AddLinkView`, `CopiedLinkModel` / `CopiedLinkBanner`, `ShareView` |
| `links/` | `StashLinks` | `LinksService`, `DevicesService`, `LinkFeed`, `LinksModel`, `LiveUpdates`, `InboxView`, `Search/`, `Details/`, `LinkOpening` |
| `open-tabs/` | `StashOpenTabs` | `OpenTabsService`, `OpenTabsBoard`, `OpenTabsModel`, `TabGroups`, `SiteGrouping`, `OpenTabsView`, `SiteIconTile` |
| `digest/` | `StashDigest` | `DigestService`, `Today`, `TodayModel`, `TodayStore`, `TodayCovers`, `EveningReminder`, `ReminderModel`, `TodayLink`, `TodayView`, `ReminderSettingsView`, `NextToReadWidget` |
| `ui/` | `StashUI` | shared views and brand: `AppMark`, `StashMark`, `PhotosStyleHeader`, `HeaderGlassButtonStyle`, `ProgressiveEdgeScrim`, `FloatingGlassBar`, `BrandPalette`, `TurnedStepsBackground`, `CoreBloom`, `Typography`, `AccountButton`, `TabBarVisibility`, `RemoteThumbnail`, `headerBanner`; `Well/`: `LinkCover`, `CoverLayout`, `CoverPicture`, `CoverPictureCache`, `RingRipple`, `.wellRefresh` |

Every service has a live version and an in-memory `Sample…` version (tests, previews, `-demo`).

## May depend on

- Each other through `Package.swift` path dependencies (`.package(path: "../api")`), never by a
  relative path into another package's sources. No cycles: `ui` and `platform` depend on nothing;
  `auth`, `capture`, `links`, `open-tabs` and `digest` on `api`, `platform` and `ui`.
- Apple's frameworks. No third-party packages unless there is no reasonable way without one.
- Nothing from `apps/ios`: features never know the app.

## Platform

- Only `platform` touches runtime services: UIKit, Security (Keychain), the App Group container,
  background `URLSession`, AuthenticationServices, `NSExtensionItem`, UserNotifications,
  BackgroundTasks, `WidgetCenter`, FoundationModels.
- Features use its types and protocols (`SecretStore`, `PasskeyAuthenticating`,
  `WebAuthenticating`, `LocalNotifying`). Tests pass in-memory or fake versions
  (`InMemorySecretStore`, `RecordingNotifications`).
- A feature talks to the api through its own service protocol (`LinksService`, `OpenTabsService`)
  with a `Sample…` version. The generated `StashAPI` client is the one exception (plain
  `URLSession`).
- `apps/ios` wires the live versions.

## Rules

- Text uses `StashUI`'s named styles (`.stashText(_:)`, `.textStyle(_:)`, `Font.stash`); meta
  lines are `MetaLine.text`.
- SwiftUI with system font and controls. Liquid Glass (`.glass`, `.glassProminent`,
  `GlassEffectContainer`) for floating controls only. Monochrome: `.tint(.primary)`, no colour
  gradients, no system blue. The one accent is copper (`Color.copper`, `BrandPalette.copper`), used
  rarely. A missing picture gets `LinkCover`, never a symbol. A tappable thing is a button or a
  link with a button style, never plain text. The sign-in screen is dark in both modes.
- A root screen's header is `.photosStyleHeader(title:subtitle:trailing:)`: large title, glass
  buttons in its row, hidden navigation bar, content under it through `ProgressiveEdgeScrim`. No
  solid bar background, hard line or collapsing title.
- A screen whose content runs under the bar (a link's cover) keeps only the system's soft scroll
  edge blur, hidden while the cover rests (`scrollEdgeEffectHidden`). `.topEdgeScrim(reach:)` is
  for content that is not a picture. A link's page shows its cover as a rounded card below the bar.
- A stack that shows link screens registers `LinkRoute` through `linkDestinations` (Today:
  `LinkStackDestinations`), on a value path. A custom bottom bar is a `safeAreaBar`.
- **A link's picture** is one framework in `StashUI` (`Well/CoverLayout.swift`), never decided per
  screen. `CoverPictureRules` accepts a picture only if it is at least 200 px wide and at most
  3:1, after `Letterbox` cuts black bars; otherwise the well. `CoverPicture` classifies it once
  into a `CoverKind`: `photo` (varied edges), `card` (flat edge, text or graphics inside) or `logo`
  (flat edge and a mark under 45% each way, a flat-edged square of 256 px or less, or nearly two
  flat colours: `TwoTone`). Every place names one `CoverFrame` (`LinkCover(frame:)`,
  `RemoteThumbnail`, `RemotePicture`): `thumbnail` (square, radius 22% of the side), `card` (about
  4:3, radius 18) or `hero` (radius 28). `CoverLayout.layout(kind:pictureAspect:frame:)` is the one
  table, with a test per cell:

  | | thumbnail | card | hero |
  |---|---|---|---|
  | photo | fill around the subject | fill around the subject | frame takes the picture's aspect (1:1 to 2:1), fill beyond |
  | card | the site's icon (`coverSiteIcon`, `SiteIconLoader`) on the edge colour; no icon: the well | trimmed card, whole, 6% inset (at least 10 pt) on its edge colour | same; frame takes the trimmed aspect (1:1 to 2:1) |
  | logo | 60% on its edge colour | 40% | 30%, frame 2:1 |
  | none | the well | the well | the well |

  `Subject` (Vision attention saliency) and `CoverCrop` anchor the fill. Always a 0.5 pt rim at
  `.primary` 10%; never stretched, no letterbox bars, no blurred backdrops. A GitHub row's cover
  is its owner's avatar (`LinkDisplay.thumbnailURL`), falling back to
  `LinkCover(fallbackImage:)`. `-demo -cover-gallery` (debug) shows every sample picture in every
  frame; `-cover-gallery-folder <path>` adds real pictures from a folder kept out of git.
- Swift 6.2 language mode, strict concurrency. Types that cross actors are `Sendable`; UI state is
  `@MainActor @Observable`.
- Typed throws (`throws(SomeError)`) for errors a caller handles.
- Personal values (Team ID) never appear here; identifiers come from the Info.plist that
  `apps/ios/project.yml` writes.
- Tests use Swift Testing, run on the macOS host, with synthetic values (`https://example.com/...`,
  `stash.example.com`). iOS-only code stays behind `#if os(iOS)` so `swift test` builds on macOS.
- Every package declares `platforms: [.iOS(.v26), .macOS(.v26)]` and `swift-tools-version: 6.2`.

## File naming

Swift convention, not kebab-case: one main type per file, named after it. Tests are
`<Subject>Tests.swift`.
