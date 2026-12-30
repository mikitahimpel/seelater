# CLAUDE.md — apps/app-store

Read the root [CLAUDE.md](../../CLAUDE.md) first.

## Purpose

The iPhone app's App Store screenshots: a tool that captures the app in the Simulator, composes
each screen with its headline in HTML rendered by Playwright, and the finished PNGs in
`screenshots/<language>/<display>/<nn>-<screen>.png`. The PNGs are store assets and live in git;
nothing here is uploaded by a script.

## Files

| File | What |
|---|---|
| `messages/<language>.json` | Eyebrow and headline per screen. English is the source; a language is one new file. |
| `scripts/screens.ts` | The order of the set, the displays and the chosen look (`DIRECTION`). |
| `scripts/capture.ts` | Seeds and captures: the app's `-demo` account, one launch per screen, agent-device taps. |
| `scripts/compose.ts` | Composes every language and display from the captures. |
| `scripts/bezel.ts` | Downloads Apple's iPhone 17 Pro Max bezel into `.cache/` (never committed). |
| `src/screen-page.ts`, `src/screens.css` | One screen's page; colours and type from `@seelater/config-design-tokens`. |
| `smoke/` | Every screen has a headline in every language; every PNG exists at the store's size, opaque. |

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

`capture` takes `--only <screen>` to retake one. It makes its own Simulator ("SeeLater App
Store", iPhone 17 Pro Max), sets English, a 12-hour clock and a 9:41 status bar with a full
battery, and shuts it down at the end. Look at every PNG before committing: a cover still
loading is a retake. Today's greeting follows the Mac's clock (the Simulator has no clock of
its own), so no headline may name a time of day.

## Rules

- **The app as it is.** Captures come from the real app in `-demo` (its invented links and tabs,
  CC0 pictures from `apps/ios/DemoPictures`), never painted by hand. A screen that needs different
  content needs a change in the demo data of `packages/ios`, in its own PR.
- **Sizes.** 6.3" (1206 x 2622, Dynamic Island medium, the size App Store Connect requires) and
  6.9" (1320 x 2868). One layout drawn for 440 x 956 points at 3x, zoomed for 402 x 874. No alpha.
- **Look.** As the landing: the shared tokens, a copper dot as the only accent, flat backgrounds,
  no gradients or glow except inside the well mark. The device is Apple's own bezel or none.
- **Headlines.** One idea per screen, two lines of at most 22 characters (the smoke test checks).
