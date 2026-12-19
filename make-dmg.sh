#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

[[ -d Data/Starter ]] || { echo "Missing Data/Starter. See README for the release media." >&2; exit 1; }
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
name="Dawn-Chorus-$version.dmg"
tools=".build/dmg-venv/bin"
python3 -m venv .build/dmg-venv
"$tools/python" -m pip install --disable-pip-version-check dmgbuild==1.6.5 ds-store==1.3.1 mac-alias==2.2.2

./build.sh test
./build.sh universal
xcrun swiftc -module-cache-path .build/ModuleCache -parse-as-library \
    Sources/Theme.swift Packaging/Background.swift -o .build/installer-art
.build/installer-art

stage=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
mounted=false
cleanup() {
    if $mounted; then hdiutil detach "$stage/check" || return 1; fi
    rm -rf -- "${stage:?}"
}
trap cleanup EXIT
"$tools/dmgbuild" -s Packaging/dmg.py "Dawn Chorus" "$stage/$name"
hdiutil verify "$stage/$name"
mkdir "$stage/check"
hdiutil attach -readonly -nobrowse -mountpoint "$stage/check" "$stage/$name"
mounted=true
app="$stage/check/Dawn Chorus.app"
codesign --verify --strict --deep "$app"
archs=$(xcrun lipo "$app/Contents/MacOS/Dawn" -archs)
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
[[ -s "$stage/check/.DS_Store" && -s "$stage/check/.background.tiff" ]]
[[ "$(readlink "$stage/check/Applications")" == /Applications ]]
diff -r ".build/Dawn Chorus.app" "$app"
hdiutil detach "$stage/check"
mounted=false
mv "$stage/$name" .build/
(cd .build && shasum -a 256 "$name" | tee "$name.sha256")
