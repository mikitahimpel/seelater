#!/bin/sh
set -eu

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"

repo="$SRCROOT/../.."
output="$repo/apps/extension/.output/safari-mv2"
destination="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"

(cd "$repo" && pnpm --filter @seelater/extension build:safari)

mkdir -p "$destination"
cp -R "$output/." "$destination/"
