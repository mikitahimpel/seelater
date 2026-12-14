# shellcheck shell=bash
# `nix run .#release-ios -- [--no-upload] [<git ref>]`: builds the iPhone app from a commit
# (default `origin/main`) and uploads it to App Store Connect for TestFlight. `--no-upload` stops
# at a signed .ipa in the output folder. See apps/ios/README.md, "Release".
#
# XCODE_VERSION comes from flake.nix. Xcode, xcodebuild and pp come from the Mac.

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
load_secrets "stash ios release" "$@"

say "Xcode"
# sed reads all of the output: `head -1` closes the pipe early, and under pipefail the SIGPIPE
# that xcodebuild then gets stops the script without a message.
installed_xcode="$(/usr/bin/xcodebuild -version | sed -n 1p)"
if [[ "$installed_xcode" != "Xcode $XCODE_VERSION" ]]; then
  die "flake.nix expects Xcode $XCODE_VERSION, found: $installed_xcode"
fi
echo "$installed_xcode"

require_env APPLE_TEAM_ID

# Signing and upload use the App Store Connect API key when the three values are set, and fall
# back to the Apple account signed in to Xcode, which may show a prompt.
asc_values=0
for name in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8; do
  if [[ -n "${!name:-}" ]]; then
    asc_values=$((asc_values + 1))
  fi
done
if [[ "$asc_values" != "0" && "$asc_values" != "3" ]]; then
  die "set all of ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8, or none"
fi

say "Commit"
sha="$(resolve_commit "$ref")"
require_green_ci "$sha"
# The build number only grows: main takes squash merges, so its commit count never goes back.
build_number="$(git -C "$release_root" rev-list --count "$sha")"
echo "$sha, CI green, build $build_number"

output="$release_root/apps/ios/build/releases/$build_number"
if [[ -f "$output/uploaded" ]]; then
  die "build $build_number was already uploaded (see $output)"
fi
mkdir -p "$output"
exec > >(tee -a "$output/release.log") 2>&1

# The Mac must not sleep during a build and upload of many minutes.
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
  release_key_file="$(mktemp "${TMPDIR:-/tmp}/stash-asc-key.XXXXXX")"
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
  -project apps/ios/Stash.xcodeproj \
  -scheme Stash \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$output/Stash.xcarchive" \
  -derivedDataPath "$release_checkout/apps/ios/build/DerivedData" \
  -allowProvisioningUpdates \
  "${auth[@]}" \
  CURRENT_PROJECT_VERSION="$build_number" \
  archive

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
  -archivePath "$output/Stash.xcarchive" \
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
