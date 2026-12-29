#!/bin/bash
# Builds MeowMuch, puts it in the Applications folder, and starts it.
# Run it again after changing the code to update the installed copy.
set -euo pipefail
cd "$(dirname "$0")"

build="$HOME/Library/Caches/MeowMuchBuild"
echo "Building MeowMuch…"
xcodebuild -project MeowMuch.xcodeproj -scheme MeowMuch -configuration Release \
    -derivedDataPath "$build" -quiet build

# Quit a running copy. The stopwatch is already saved, so it carries on afterwards.
pkill -x MeowMuch && sleep 1 || true

rm -rf /Applications/MeowMuch.app
ditto "$build/Build/Products/Release/MeowMuch.app" /Applications/MeowMuch.app
open /Applications/MeowMuch.app
echo "Done. MeowMuch is in your Applications folder and running."
