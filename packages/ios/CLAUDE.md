# CLAUDE.md — packages/ios

Read the root [CLAUDE.md](../../CLAUDE.md) first. This file adds the rules for the iOS context.
The app that composes these packages is `apps/ios` (see [apps/ios/README.md](../../apps/ios/README.md)).

## Purpose

Swift packages, one job each. pnpm and turbo skip them (no `package.json`); they are built and
tested on a Mac with `swift test` and `xcodebuild` (no macOS CI job for now).

| Package | Module | Contents |
|---|---|---|
| `api/` | `StashAPI` | the API client, generated from `openapi.json` by `pnpm codegen` (see its README) |
| `platform/` | `StashPlatform` | `AppConfiguration` (from the Info.plist), `KeychainStore` / `SecretStore`, `SharedContainer` (App Group folders), `BackgroundTransfer` (background `URLSession` uploads), `SystemPasskeyAuthenticator` (passkeys via SwiftUI's `AuthorizationController`), `SystemWebAuthenticator` (`ASWebAuthenticationSession`, for Google), `SharedItemReader` (the share sheet's items), `WebExtensionRequest` (a native message from the Safari extension), `DeviceInfo`, `SafariView` (the in-app browser), `Clipboard`, `DeviceTilt` (CoreMotion lean for covers), `SystemRefreshIndicator`, `TabGrouping` (names topics for tabs: `OnDeviceTabGrouping` over Apple's on-device model with guided generation, `UnavailableTabGrouping`, `FakeTabGrouping`), `SiteIconLoader` (a site's own apple-touch-icon, then favicon.ico, cached on disk), `SearchIntentParsing` (a phrase in plain words → `SearchIntent`: `OnDeviceSearchIntentParser` over Foundation Models, `NoSearchIntentParser`, `FakeSearchIntentParser`; `SearchPeriod` works the dates out, the model only names the period) |
| `auth/` | `StashAuth` | `SignInFlow` (passkey → web session → `ios` device and token → logout), `GoogleSignInFlow` (web sheet with PKCE → one-time code → `ios` device and token), `CredentialStore` (the token in the shared Keychain), `WebExtensionConfig` (the token's answer to the Safari extension), `AccountModel`, `SignInView` (its mark a toy: tap to ripple, drag to turn), `SignInGate` (sign-in until signed in, then the app out of the core's light), `AccountView` |
| `capture/` | `StashCapture` | `CaptureQueue` (one request body per file in the App Group), `CaptureUploader` (background upload, what each status means), `CaptureService` (save = queue + upload), `ShareView` |
| `links/` | `StashLinks` | `LinksService` (live and `SampleLinksService`), `DevicesService` (the devices and `open-url` commands, live and `SampleDevicesService`), `LinkFeed` (a feed with changes laid over it, one space), `LinksModel` (Inbox, search, a link's screen, Done, Delete with Undo, edit, Open on another device, notices and haptics), `LiveUpdates` (`GET /events` while in the foreground, catch-up with `updatedSince`), `InboxView`, `Search/` (`SearchView` with its glass `SearchField` under the header, `SearchHome`, the empty state; `SearchSuggestions`, `RecentSearches`; `SearchFilters`, `UnderstoodSearch` and `UnderstoodChips`: a phrase in plain words read by the on-device model, shown as removable glass chips, run with those filters; `SearchPhrase`, the keyword shortcut), `Details/` (`LinkDetailView`, `LinkEditView`), `LinkOpening` (in-app Safari or Safari) |
| `open-tabs/` | `StashOpenTabs` | `OpenTabsService` (live and `SampleOpenTabsService`), `OpenTabsBoard` (every device's tabs, laid over by `tabs.updated`), `OpenTabsModel` (Done, Save, the sections by device, newest first (the default), or by topic with the site fallback, kept as `TabGroupBy`, the Older than 2 weeks filter, Close all and Save all with Undo), `TabGroups` and `SiteGrouping` (the sections and the fallback by site), `OpenTabsView`, `SiteIconTile` (a site's own icon over `LinkCover`) |
| `digest/` | `StashDigest` | `DigestService` (live and `SampleDigestService`), `Today` (the day's picks from the digest and the Inbox), `TodayModel`, `TodayStore` (the snapshot in the App Group), `TodayCovers` (the picks' pictures beside it), `EveningReminder` and `ReminderModel`, `TodayLink` (the widget's URLs), `TodayView`, `ReminderSettingsView`, `NextToReadWidget` |
| `ui/` | `StashUI` | shared views: `AppMark`, `StashMark`, `StatusMessage`, `FloatingGlassBar`, `RemoteThumbnail`, `SolidButtonStyle`, `PhotosStyleHeader` (with an `accessory` under the title, Search's field), `HeaderGlassButtonStyle` (the header's 44 pt glass circle) and `ProgressiveEdgeScrim` (a root screen's header, and the blur and darkening at a screen's edge); the brand: `BrandPalette` (the mark's colours, `copper` the one accent) `TurnedStepsBackground` (the mark's turned steps as rings over a screen, with a dial, a touch ripple and a collapse into the core) and `CoreBloom` (the core's light opening over a screen, only in passing); `Well/`: the motion kit (`LinkCover`, the one cover, alive with scroll, tilt and press; `.sinkIntoWell`; `RingRipple`; `.wellRefresh`; `.wellDropIn`; `CoverTilt`, `.coverPress`), `Typography` (the one type system in SF text styles, the sign-in's `display` / `lead` / `action` / `fine` too: `.stashText(.rowTitle)` and friends, `Font.stash`, `MetaLine`; `WholeWordsText` cuts at a word), `RemoteThumbnail` and `RemotePicture` (over `LinkCover`), the `.solid` and `.glassCapsule` button styles, `Color.copper`, `AccountButton` (the person button that opens Account, from the `showAccount` environment action) |

## May depend on

- Each other, through `Package.swift` path dependencies (`.package(path: "../api")`), never by a
  relative path into another package's sources. No cycles: `ui` and `platform` depend on nothing,
  `auth`, `capture` and `links` on `api`, `platform` and `ui`; `open-tabs` on `api`, `platform` and `ui`;
  `digest` on `api`, `platform` and `ui`.
- Apple's frameworks. No third-party packages unless there is no reasonable way without one.
- Nothing from `apps/ios`: features never know the app.

## Platform

Only `platform` touches runtime services: UIKit, Security (Keychain), the App Group container,
`URLSession` background configurations, AuthenticationServices, `NSExtensionItem`,
UserNotifications, BackgroundTasks, `WidgetCenter` and FoundationModels (the on-device model). Features use its types and protocols
(`SecretStore`, `PasskeyAuthenticating`, `WebAuthenticating`, `LocalNotifying`) and tests pass
in-memory or fake versions (`InMemorySecretStore`, `RecordingNotifications`). A feature that talks
to the api does it through its own service protocol (`LinksService`, `OpenTabsService`) with an
in-memory `Sample…` version that tests, SwiftUI previews and the app's `-demo` launch share. The
generated `StashAPI` client does plain `URLSession` HTTP and is the exception, as the api
context's own client. `apps/ios` wires
the live versions.

## Rules

- Text is set with `StashUI`'s named styles (`.stashText(_:)`, `.textStyle(_:)`, `Font.stash`), all
  SF text styles; meta lines are one style with monospaced digits (`MetaLine.text`).
- SwiftUI with the system font and system controls; iOS 26 Liquid Glass (`.glass`,
  `.glassProminent`, `GlassEffectContainer`) for floating controls only. Calm and monochrome:
  `.tint(.primary)`, no colour gradients, no system blue. The one accent is the mark's
  copper (`Color.copper` in the lists, `BrandPalette.copper` on the sign-in), used rarely (a set
  state, the Open on <device> swipe). A missing picture gets `LinkCover`, never a symbol. The
  sign-in screen is the brand's moment: dark in both modes, the mark's steps as hairline rings.
  A control looks like a control: a tappable thing is a button or a link with a button style,
  never plain text.
- A root screen's header is `.photosStyleHeader(title:subtitle:trailing:)` (`StashUI`), as in
  Photos: the large bold title stays large at the top left, Liquid Glass buttons share its row,
  the navigation bar is hidden, and content runs under it through `ProgressiveEdgeScrim` (a
  blur and the page colour, eased to nothing), never a solid bar background, a hard line or a
  title that collapses into the bar. A screen whose content runs under the bar (a link's cover)
  keeps only the system's soft scroll edge blur over a picture, never the page colour, and not even that while the cover rests (`scrollEdgeEffectHidden` until text scrolls under the bar)
  (`.topEdgeScrim(reach:)` is for content that is not a picture). A picture is a cover only if
  `CoverPictureRules` accepts it (at least 200 px wide, at most 3:1), a photo drawn aspect-fill,
  a picture with a flat-coloured edge (a GitHub card, a logo) whole on that colour (`PictureInFrame`),
  with black letterbox bars cut away (`Letterbox`); otherwise the well. A link's page shows its
  cover as a rounded card below the bar, never under the status bar. A GitHub link's row cover is
  its owner's avatar (`LinkDisplay.thumbnailURL`). A stack that shows link screens registers `LinkRoute` through
  `linkDestinations` (Today through `LinkStackDestinations`), on a value path. A custom bar at the bottom is a `safeAreaBar`, so the system's
  scroll edge effect covers it.
- Swift 6.2 language mode with strict concurrency. Types that cross actors are `Sendable`; UI
  state is `@MainActor @Observable`.
- Typed throws (`throws(SomeError)`) for the errors a caller handles, as the generated client does.
- Personal values (Team ID) never appear here; identifiers come from the Info.plist that
  `apps/ios/project.yml` writes.
- Tests use Swift Testing (`import Testing`), run on the macOS host, and use synthetic values
  (`https://example.com/...`, `stash.example.com`). Code that only exists on iOS stays behind
  `#if os(iOS)` so `swift test` builds on macOS.
- Every package declares `platforms: [.iOS(.v26), .macOS(.v26)]` and `swift-tools-version: 6.2`.

## File naming

Swift convention, not kebab-case: one main type per file, named after it (`SignInFlow.swift`,
`CaptureQueue.swift`). Tests are `<Subject>Tests.swift`.
