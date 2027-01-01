# CLAUDE.md — apps/app-store

Read the root [CLAUDE.md](../../CLAUDE.md) first.

## Purpose

The iPhone app's App Store screenshots: a tool that captures the app in the Simulator, composes
the whole set as one strip of frames in HTML rendered by Playwright, cuts it into one picture per
frame, and the finished PNGs in `screenshots/<language>/<display>/<nn>-<frame>.png`. The PNGs
are store assets and live in git; nothing here is uploaded by a script.

## Files

| File | What |
|---|---|
| `messages/<language>.json` | Eyebrow and headline per frame. English is the source; a language is one new file. |
| `scripts/screens.ts` | The frames in order, the captures they use, the displays. |
| `scripts/capture.ts` | The captures: the app's `-demo` account, one launch per capture, agent-device taps; the widget from the Home Screen's widget gallery. |
| `scripts/compose.ts` | Composes the strip for every language and display and cuts it into frames. |
| `scripts/bezel.ts` | Downloads Apple's iPhone 17 Pro Max bezel into `.cache/` (never committed). |
| `src/strip-layout.ts` | Where each frame's objects sit (phones, lifted UI, the icon); objects may cross seams. |
| `src/strip-page.ts`, `src/strip.css` | The strip's page and its objects; colours from `@seelater/config-design-tokens`. |
| `smoke/` | Every frame has a headline in every language; every PNG exists at the store's size, opaque. |

## Make the set (Mac, inside `nix develop`)

```sh
maitred acquire ios-sim
cd apps/ios && xcodegen generate
maitred run xcodebuild -- xcodebuild -project SeeLater.xcodeproj -scheme SeeLater \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -derivedDataPath build \
  CODE_SIGN_IDENTITY=- build
cd ../..
pnpm --filter @seelater/app-store capture apps/ios/build/Build/Products/Debug-iphonesimulator/SeeLater.app
pnpm --filter @seelater/app-store compose
maitred release ios-sim
```

`capture` takes `--only <capture>` to retake one. It makes its own Simulator ("SeeLater App
Store", iPhone 17 Pro Max), sets English, a 12-hour clock and a 9:41 status bar with a full
battery, and shuts it down at the end. Look at every PNG before committing: a cover still
loading is a retake. Today's greeting follows the Mac's clock (the Simulator has no clock of
its own), so no headline may name a time of day.

## Rules

- **The app as it is.** Captures come from the real app in `-demo` (its invented links and tabs,
  CC0 pictures from `apps/ios/DemoPictures`), never painted by hand. A screen that needs different
  content needs a change in the demo data of `packages/ios`, in its own PR. One exception: the
  share extension's confirmation is drawn as a system card with the extension's own words and
  the real icon, since its real view sits on a brown backdrop that reads badly out of context.
- **Sizes.** 6.3" (1206 x 2622, Dynamic Island medium, the size App Store Connect requires) and
  6.9" (1320 x 2868). One layout drawn for 440 x 956 points at 3x, zoomed for 402 x 874. No alpha.
- **Look.** Flat near-black with grain, copper as the only accent, no gradients or glow behind
  devices. Light comes from the objects: the app icon (its own picture, never redrawn) and the
  app's screens. The device is Apple's own bezel or none; a browser window has no OS chrome.
- **Headlines.** One idea per frame, two lines, one size for every frame (76 pt SF Pro Heavy).
  `compose` fails when a line is wider than the frame's text column: shorten the headline,
  never the type. The smoke test also caps a line at 14 characters.
- **Fonts.** SF Pro and SF Mono are loaded from `/System/Library/Fonts`, so compose runs on a
  Mac; by family name headless Chromium falls back to Courier.
