# shellcheck shell=bash

usage="usage: nix run .#release-ios -- [--no-upload] [<git ref>]"
upload=1
ref="origin/main"
for argument in "$@"; do
  case "$argument" in
    --no-upload) upload=0 ;;
    -h | --help)
      echo "$usage"
      exit 0
      ;;
    -*) die "unknown option: $argument ($usage)" ;;
    *) ref="$argument" ;;
  esac
done

find_repo_root
load_secrets "seelater ios release" "$@"

say "Xcode"
# sed reads all of the output: `head -1` closes the pipe early, and under pipefail the SIGPIPE
# that xcodebuild then gets stops the script without a message.
installed_xcode="$(/usr/bin/xcodebuild -version | sed -n 1p)"
if [[ "$installed_xcode" != "Xcode $XCODE_VERSION" ]]; then
  die "flake.nix expects Xcode $XCODE_VERSION, found: $installed_xcode"
fi
echo "$installed_xcode"

require_env APPLE_TEAM_ID

asc_values=0
for name in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8; do
  if [[ -n "${!name:-}" ]]; then
    asc_values=$((asc_values + 1))
  fi
done
if [[ "$asc_values" != "0" && "$asc_values" != "3" ]]; then
  die "set all of ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8, or none"
fi

# Like the App Store Connect key below, the token leaves the environment before xcodebuild, which
# writes its whole environment into the build log.
sentry_token="${SENTRY_AUTH_TOKEN:-}"
unset SENTRY_AUTH_TOKEN

say "Commit"
sha="$(resolve_commit "$ref")"
require_green_ci "$sha"
build_number="$(git -C "$release_root" rev-list --count "$sha")"
echo "$sha, CI green, build $build_number"

output="$release_root/apps/ios/build/releases/$build_number"
if [[ -f "$output/uploaded" ]]; then
  die "build $build_number was already uploaded (see $output)"
fi
mkdir -p "$output"
exec > >(tee -a "$output/release.log") 2>&1

/usr/bin/caffeinate -i -w "$$" &

say "Checkout and generated code"
make_checkout "$sha"
cd "$release_checkout"
pnpm install --frozen-lockfile
pnpm codegen
(cd apps/ios && xcodegen generate)
version="$(sed -n -E 's/^ *MARKETING_VERSION: "([^"]+)"$/\1/p' apps/ios/project.yml | head -1)"

auth=()
if [[ "$asc_values" == "3" ]]; then
  release_key_file="$(mktemp "${TMPDIR:-/tmp}/seelater-asc-key.XXXXXX")"
  chmod 600 "$release_key_file"
  printf '%s\n' "$ASC_KEY_P8" >"$release_key_file"
  auth=(
    -authenticationKeyPath "$release_key_file"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
  )
  # xcodebuild writes its whole environment into the build log, so the key leaves the
  # environment once it is in the file and the arguments.
  unset ASC_KEY_P8
else
  echo "No App Store Connect API key: signing with the Apple account in Xcode."
fi

say "Archive $version ($build_number)"
/usr/bin/xcodebuild \
  -project apps/ios/SeeLater.xcodeproj \
  -scheme SeeLater \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$output/SeeLater.xcarchive" \
  -derivedDataPath "$release_checkout/apps/ios/build/DerivedData" \
  -allowProvisioningUpdates \
  "${auth[@]}" \
  CURRENT_PROJECT_VERSION="$build_number" \
  archive

say "Debug symbols for Sentry"
if [[ -n "$sentry_token" && -n "${SENTRY_ORG:-}" && -n "${SENTRY_PROJECT:-}" ]]; then
  if SENTRY_AUTH_TOKEN="$sentry_token" sentry-cli debug-files upload \
    --org "$SENTRY_ORG" --project "$SENTRY_PROJECT" \
    "$output/SeeLater.xcarchive/dSYMs"; then
    echo "dSYMs uploaded"
  else
    echo "warning: the dSYM upload failed; crashes of this build will not be symbolicated" >&2
  fi
else
  echo "Skipped: set SENTRY_AUTH_TOKEN, SENTRY_ORG and SENTRY_PROJECT to upload dSYMs."
fi

export_options="$release_checkout/apps/ios/ExportOptions.plist"
if [[ "$upload" == "0" ]]; then
  cp "$export_options" "$output/ExportOptions.plist"
  export_options="$output/ExportOptions.plist"
  /usr/bin/plutil -replace destination -string export "$export_options"
  say "Export $version ($build_number)"
else
  say "Upload $version ($build_number) to App Store Connect"
fi
/usr/bin/xcodebuild \
  -exportArchive \
  -archivePath "$output/SeeLater.xcarchive" \
  -exportPath "$output/export" \
  -exportOptionsPlist "$export_options" \
  -allowProvisioningUpdates \
  "${auth[@]}"

if [[ "$upload" == "1" ]]; then
  printf '%s %s (%s)\n' "$sha" "$version" "$build_number" >"$output/uploaded"
  result="uploaded; TestFlight lists it after Apple's processing"
else
  result="exported to $output/export"
fi

say "Done"
echo "SeeLater $version ($build_number) from $sha: $result"
echo "Log and archive: $output"
/usr/bin/osascript -e "display notification \"$version ($build_number): $result\" \
  with title \"SeeLater release\"" || true
