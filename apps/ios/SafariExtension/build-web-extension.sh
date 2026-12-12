#!/bin/sh
# Builds the Safari version of apps/extension (WXT, `build:safari`) and copies it into the Safari
# Web Extension's bundle, where Safari looks for manifest.json. Run by the StashSafari target of
# project.yml before it compiles; Xcode sets SRCROOT, TARGET_BUILD_DIR and
# UNLOCALIZED_RESOURCES_FOLDER_PATH.
set -eu

# The caller's tools first (the flake's, under `nix run .#release-ios`), then where a Mac keeps
# them when Xcode itself starts the build with a bare PATH.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"

repo="$SRCROOT/../.."
output="$repo/apps/extension/.output/safari-mv2"
destination="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"

(cd "$repo" && pnpm --filter @stash/extension build:safari)

# Copy the contents, not the folder: manifest.json must sit at the top of the bundle's resources.
# No --delete: the bundle also holds the extension's binary and Info.plist.
mkdir -p "$destination"
cp -R "$output/." "$destination/"
