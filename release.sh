#!/bin/bash
# Makes a downloadable MeowMuch.
#
#   ./release.sh 1.1             sets the version and builds dist/MeowMuch.dmg
#   ./release.sh 1.1 --publish   does the same, then puts it on GitHub as a release
#
# Write what's new in RELEASE_NOTES.md first. Once a release is published, existing
# copies tell people about it.
set -euo pipefail
cd "$(dirname "$0")"

version="${1:-}"
if ! [[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    echo "Say which version to make, for example: ./release.sh 1.1" >&2
    exit 1
fi
publish=false
if [[ "${2:-}" == "--publish" ]]; then
    publish=true
elif [[ -n "${2:-}" ]]; then
    echo "I don't know the option ${2}." >&2
    exit 1
fi

repo="Turkeytowel/MeowMuch"
build="$HOME/Library/Caches/MeowMuchBuild"

# 0.1.0 is the music adapter's own version.
sed -i '' -E "/MARKETING_VERSION = 0\.1\.0;/! s/MARKETING_VERSION = [0-9.]+;/MARKETING_VERSION = $version;/" \
    MeowMuch.xcodeproj/project.pbxproj

if $publish; then
    # Check everything before the slow part.
    if [[ "$(gh repo view "$repo" --json visibility --jq .visibility)" != "PUBLIC" ]]; then
        echo "The GitHub repository is private, so nobody could download this. Make it public first." >&2
        exit 1
    fi
    if gh release view "v$version" --repo "$repo" >/dev/null 2>&1; then
        echo "Version $version is already published. Pick a higher number." >&2
        exit 1
    fi
    git fetch -q origin
    if [[ -n "$(git status --porcelain)" || "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
        echo "Commit and push your changes first, including the new version number, so the code matches the download." >&2
        exit 1
    fi
fi

echo "Building MeowMuch ${version}…"
xcodebuild -project MeowMuch.xcodeproj -scheme MeowMuch -configuration Release \
    -derivedDataPath "$build" -quiet build
app="$build/Build/Products/Release/MeowMuch.app"
codesign --verify --deep --strict "$app"

echo "Packing the download…"
folder="$(mktemp -d)"
trap 'rm -rf "$folder"' EXIT
ditto "$app" "$folder/MeowMuch.app"
ln -s /Applications "$folder/Applications"
mkdir -p dist
hdiutil create -quiet -ov -volname MeowMuch -srcfolder "$folder" -format UDZO dist/MeowMuch.dmg

if $publish; then
    gh release create "v$version" dist/MeowMuch.dmg --repo "$repo" --target "$(git rev-parse HEAD)" \
        --title "MeowMuch $version" --notes-file RELEASE_NOTES.md
else
    echo "Done. The download is dist/MeowMuch.dmg. Nothing has been published."
fi
