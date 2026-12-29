#!/bin/bash
# Package a stapled app. Keep Sparkle's signed ZIP feed separate from the installer.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${1:?Provide the notarized Backstage.app}" "${2:?Provide a new output directory}" "${3:?Provide the previous build number}"
app="$(cd "$1" && pwd)"
[[ "${app##*/}" == Backstage.app && ! -e "$2" ]]
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
tools="$PWD/.build/artifacts/$(basename "$PWD" | tr '[:upper:]' '[:lower:]')/Sparkle/bin"
test "$("$tools/generate_keys" --account local.backstage.portal -p)" = "$(plutil -extract SUPublicEDKey raw "$app/Contents/Info.plist")"
test "$(plutil -extract SUFeedURL raw "$app/Contents/Info.plist")" = https://github.com/stormixus/Backstage/releases/latest/download/appcast.xml
mkdir "$2"
out="$(cd "$2" && pwd)"
stem="Backstage-$version-arm64"
python3 -B script/release.py "$app" --mode release --previous "$3" --archive "$out/$stem.zip"
"$tools/generate_appcast" --account local.backstage.portal --download-url-prefix "https://github.com/stormixus/Backstage/releases/download/v$version/" --maximum-deltas 0 "$out"
"$tools/sign_update" --account local.backstage.portal --verify "$out/appcast.xml"
grep -Fq "/v$version/$stem.zip" "$out/appcast.xml"
export BACKSTAGE_NOTARIZED_APP="$app"
uvx --from dmgbuild==1.6.7 dmgbuild -s script/dmg_settings.py Backstage "$out/$stem.dmg"
hdiutil verify "$out/$stem.dmg"
mount=$(mktemp -d)
trap 'hdiutil detach "$mount" >/dev/null || true; rmdir "$mount" || true' EXIT
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$out/$stem.dmg"
test "$(readlink "$mount/Applications")" = /Applications
python3 -B script/release.py "$mount/Backstage.app" --mode release --previous "$3"
cmp "$app/Contents/MacOS/Backstage" "$mount/Backstage.app/Contents/MacOS/Backstage"
cd "$out"
shasum -a 256 "$stem.dmg" "$stem.zip" > SHA256SUMS
shasum -a 256 -c SHA256SUMS
