# CLAUDE.md — packages/ios

Root [CLAUDE.md](../../CLAUDE.md) first. The composing app is `apps/ios` ([README](../../apps/ios/README.md)).

Swift packages, outside pnpm and turbo; build and test on a Mac with `swift test` and `xcodebuild`.
CI runs `swift test` for every package (job `swift-tests`, runner `xcode-27`, the Xcode of `flake.nix`).

| Dir | Module | Contents |
|---|---|---|
| `api/` | `SeeLaterAPI` | generated client (`pnpm codegen`) |
| `platform/` | `SeeLaterPlatform` | runtime services: configuration, Keychain, shared container, background transfer, authenticators, share reader, device info, clipboard, site icons, on-device search intent |
| `auth/` | `SeeLaterAuth` | sign-in flows, credentials, account model and views, Claude onboarding |
| `capture/` | `SeeLaterCapture` | capture queue and uploader, add-link, share view |
| `links/` | `SeeLaterLinks` | links and devices services, feed, live updates, inbox, search, details |
| `open-tabs/` | `SeeLaterOpenTabs` | open-tabs service, board, tab groups, site grouping |
| `digest/` | `SeeLaterDigest` | Today, evening reminder, widget |
| `crash-reporting/` | `SeeLaterCrashReporting` | Sentry start, `CrashScrubber` (nothing the user saved leaves the phone), [docs/sentry.md](../../docs/sentry.md) |
| `ui/` | `SeeLaterUI` | shared views and brand (`BrandPalette`, `rootNavigationTitle`, `FloatingGlassBar`, ...); `Well/` link covers |

Every service has a live version and an in-memory `Sample…` version (tests, previews, `-demo`).

## Dependencies

- Through `Package.swift` path dependencies, never relative paths into another package. No cycles:
  `ui` and `platform` depend on nothing; `auth`, `capture`, `links`, `open-tabs`, `digest` on
  `api`, `platform`, `ui`. Nothing from `apps/ios`.
- Apple frameworks only; no third-party packages without a strong reason. The one: `sentry-cocoa`,
  pinned exactly, only in `crash-reporting` (a crash on a user's phone is invisible otherwise). That
  package depends on nothing of ours; `apps/ios` starts it first thing in each target.

## Platform

- Only `platform` touches UIKit, Security, the App Group container, background `URLSession`,
  AuthenticationServices, `NSExtensionItem`, UserNotifications, BackgroundTasks, `WidgetCenter`,
  FoundationModels. Features use its protocols (`SecretStore`, `PasskeyAuthenticating`,
  `WebAuthenticating`, `LocalNotifying`); tests pass in-memory versions.
- A feature talks to the api through its own service protocol (`LinksService`, ...) with a
  `Sample…` version. The generated `SeeLaterAPI` client uses plain `URLSession`.
- `apps/ios` wires the live versions.

## Rules

- Text uses `SeeLaterUI`'s named styles (`.seeLaterText(_:)`, `.textStyle(_:)`, `Font.seelater`); meta lines
  `MetaLine.text`.
- SwiftUI with system font and controls. Liquid Glass (`.glass`, `.glassProminent`,
  `GlassEffectContainer`) for floating controls only. Monochrome: `.tint(.primary)`, no colour
  gradients, no system blue; the one accent is copper (`Color.copper`), used rarely. A missing
  picture gets `LinkCover`, never a symbol. A tappable thing is a button or link with a button
  style, never plain text. The sign-in screen is dark in both modes.
- A root screen's header is the system navigation bar: `.rootNavigationTitle(_:subtitle:)` (large
  title on the bar's row, `navigationSubtitle` under it), buttons as `ToolbarItem`s
  (`accountToolbarButton`), search as `.searchable` in the bar's drawer, a filter row as a
  `safeAreaBar(edge: .top)` under the bar, a banner as the list's first row. Never hide the bar or
  draw a header of our own: the bar hands its title and items to a pushed screen within the
  transition, including interactive and cancelled ones, and a hand-made header cannot follow it.
- Content scrolling under a bar fades into its blur with `.scrollEdgeEffectStyle(.soft, for: .top)`,
  never the hard edge: `rootNavigationTitle` sets it for root screens (and the `safeAreaBar` under
  them); a sheet's `NavigationStack` (Account) sets it itself.
- A screen whose content runs under the bar (a link's cover) keeps only the system's soft edge
  blur, hidden while the cover rests (`scrollEdgeEffectHidden`). A link's page shows its cover as a rounded card below the bar.
- A stack showing link screens registers `LinkRoute` through `linkDestinations` (Today:
  `LinkStackDestinations`) on a value path. A custom bottom bar is a `safeAreaBar`.
- The app's tab bar floats over the tab view and never changes its safe area; a root screen keeps
  its room with `tabBarRoom()`. Hiding it for a pushed screen only slides and fades it, so no
  tab lays out again during a push or pop.
- A link's screen opens with the system push and closes with the system back and edge swipe: no
  zoom or matched transition (iOS can leave a zoom's source row hidden after the pop), and nothing
  heavy on the main thread while it moves. Destinations are typed (`navigationDestination(for:)`),
  never `AnyView`; Today takes the links package's `LinkStackDestinations` as a `ViewModifier`.
- **A link's picture** is one framework in `SeeLaterUI` (`Well/CoverLayout.swift`), never decided per
  screen. `CoverPictureRules` accepts a picture only if at least 200 px wide and at most 3:1 after
  `Letterbox` cuts the picture's own flat bars (black, or white above and below a light card);
  else the well. `CoverPicture` classifies it once into `CoverKind`:
  `photo` (varied edges), `card` (flat edge, text or graphics inside) or `logo` (flat edge and a
  mark under 45% each way, a flat-edged square of 256 px or less, or nearly two flat colours:
  `TwoTone`, which also needs three quarters of the pixels within 16 levels of the two, so a soft
  photo in two hues stays a photo). Every place names one `CoverFrame` (`LinkCover(frame:)`,
  `RemoteThumbnail`, `RemotePicture`): `thumbnail` (square, radius 22% of the side), `card` (about 4:3, radius 18) or
  `hero` (radius 28). The hero's shape never waits for the picture (`CoverFrame.aspect`): 3:2 when
  the link names a picture, 2:1 (the well) when it names none, so nothing moves when it loads. A video link (`type` video) that names a picture is 16:9 in every
  frame (`CoverFrame.videoAspect`): a thumbnail is a 16:9 tile as wide as the square, a card's tile
  sits on the card's bottom line, the hero is 16:9. The Add sheet, before the link is saved, takes it from the
  page (`LinkPreview.isVideo`: `og:type` `video.*` or an `og:video`). `CoverLayout.layout(kind:frame:videoFrame:)` is the
  one table, a test per cell:

  | | thumbnail | card | hero |
  |---|---|---|---|
  | photo | fill around the subject | same | same |
  | card | trimmed card, whole, 6% inset (at least 10 pt) on its edge colour: the same picture as the link's page | same | same |
  | logo | 60% on its edge colour | 40% | 30% |
  | none | the site's icon (`coverSiteIcon`, `SiteIconLoader`), 55%, on its own edge colour or a neutral fill; no icon: the well | same | the well |
  | video frame | the picture with only even bars cut (`Letterbox.evenBarsCut`: the bars of a 4:3 thumbnail or a pillarbox; a dark studio along one edge stays), filled around its centre: all of a 16:9 frame. Only a landscape picture (`CoverPicture.isVideoFrame`, 1.3 to 1.85); any other picture of a video takes its kind's row | same | same |

  `Subject` (Vision saliency) and `CoverCrop` anchor the fill. A photo always fills, however tall,
  wide or small: a photo has no flat ground, so room beside it reads as bands. Only a card or a
  logo sits whole, on its flat edge colour, which is its own ground, so there is no seam; a card or
  logo is drawn no larger than 1.5 device pixels per picture pixel (`CoverSharpness`). Always a
  0.5 pt rim at `.primary` 10%; never stretched, no inner border or inset round a photo, no
  blurred backdrops. Pictures decode at 2400 px at most. `Letterbox` takes a bar's colour from the
  outermost row or column and cuts while rows stay within 8 levels of it (JPEG noise; a light grey
  ground sits 15 or more off white), on one axis only (a mark on black is a logo, not bars); `FlatEdge` takes the colour that three sides agree on (a card with an accent bar is still a card). Small frames of a repo show its owner's avatar (`OwnerAvatar`). A GitHub row's cover is its
  owner's avatar (`LinkDisplay.thumbnailURL`), falling back to `LinkCover(fallbackImage:)`.
  Today's lead card (`RemotePicture(omitsWeakPicture:)`) is laid out without a cover when the link
  has no picture or a photo or card under 720 px wide (`CoverPictureRules.leads`), never the well.
  `SiteIconLoader` finds a site's icon in order: `/apple-touch-icon.png`, the icons the home page
  declares (`DeclaredIcons`: touch icons first, largest first, no SVG), `/favicon.ico` (its
  largest frame), the browser's reported icon; it stops at the first of 96 px or more, else keeps
  the largest. A link's page leads its site name with that icon (`SiteIconLabel`, its place kept
  while looking it up), or shows the name alone. A site icon is drawn as the site drew it, clipped
  to 22% radius (`SiteIconImage`), never on a white plate; only a dark mark on a clear ground
  (`SiteIcon.isDarkMarkOnClear`) sits on the neutral `.fill.secondary` plate, in dark mode.
  `-demo -cover-gallery` (debug) shows every sample picture in every frame;
  `-cover-gallery-folder <path>` adds real pictures from a folder kept out of git;
  `-cover-gallery-only <name,name>` shows only those samples.
  Debug builds bundle CC0 photos for the `-demo` links (`apps/ios/DemoPictures`, credits in its
  `CREDITS.md`, read through `DemoPictures`); Release has none. A few samples keep the well on
  purpose. New demo pictures must be CC0 or public domain.
- **Loading never leaves a screen empty.** Models take a `ResponseCache` (`SeeLaterAPI`, last
  response per screen in Caches, per user, cleared on sign-out) and show it at once; with nothing
  cached a screen draws a skeleton of its real layout and reserves its header subtitle
  (`LoadingPlaceholderText`). Views reload on `hasReloaded`, not `isLoaded`.
  Pull to refresh (`wellRefresh`) shows the well at full size in room the list keeps open while
  it runs; waves leave its core (`WellRefreshMotion`); still under Reduce Motion.
- **One skeleton style** (`SeeLaterUI/Skeleton.swift`): `SkeletonLine(style, width:)` (a capsule
  sized from the real text style, so it follows Dynamic Type), `SkeletonTile`, `SkeletonCover(frame)`
  (a plain tile with the real cover radius, never the well), widths from `SkeletonWidths`, and
  `.skeleton()` on the group: `tertiarySystemFill`, 1.6 s ease-in-out breathing from the wall clock,
  still under Reduce Motion. No `redacted`. A screen adds `.skeletonHandoff(value:)` so real content
  fades in over 0.25 s; the skeleton leaves with `.transition(.identity)`. `LinkCover` shows the
  tile until the picture is resolved, then fades. Web and the extension share the same tokens and timing.
- Swift 6.2 language mode, strict concurrency: cross-actor types are `Sendable`, UI state is
  `@MainActor @Observable`. Typed throws for errors a caller handles.
- No personal values (Team ID): identifiers come from the Info.plist `apps/ios/project.yml` writes.
- Tests use Swift Testing on the macOS host with synthetic values (`https://example.com/...`);
  iOS-only code stays behind `#if os(iOS)`.
- Every package declares `platforms: [.iOS(.v26), .macOS(.v26)]`, `swift-tools-version: 6.2`.
- File naming is Swift's, not kebab-case: one main type per file; tests `<Subject>Tests.swift`.
