#!/bin/bash
# Builds Island, puts it in the Applications folder, and starts it.
# Run it again after changing the code to update the installed copy.
set -euo pipefail
cd "$(dirname "$0")"

build="$HOME/Library/Caches/IslandBuild"
echo "Building Island…"
xcodebuild -project Island.xcodeproj -scheme Island -configuration Release \
    -derivedDataPath "$build" -quiet build

# Quit a running copy. The stopwatch is already saved, so it carries on afterwards.
pkill -x Island && sleep 1 || true

rm -rf /Applications/Island.app
ditto "$build/Build/Products/Release/Island.app" /Applications/Island.app
open /Applications/Island.app
echo "Done. Island is in your Applications folder and running."
