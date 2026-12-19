#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# Only ship explicitly listed resources.
mkdir -p .build
stage=$(mktemp -d .build/stage.XXXXXXXX)
trap 'rm -rf -- "${stage:?}"' EXIT
app="$stage/Dawn Chorus.app"
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
cp LICENSE THIRD_PARTY_NOTICES.md Resources/birds.json Resources/mnemonics.json Resources/Dawn.icns "$resources/"
compile=(xcrun swiftc -module-cache-path .build/ModuleCache -parse-as-library)
minimum=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" Info.plist)
case "${1:-build}" in
    test)
        sources=()
        for src in Sources/*.swift; do
            [[ "$src" == Sources/Dawn.swift ]] || sources+=("$src")
        done
        "${compile[@]}" -target "${TEST_ARCH:-$(uname -m)}-apple-macos$minimum" "${sources[@]}" Tests/Checks.swift -o "$app/Contents/MacOS/Dawn"
        "$app/Contents/MacOS/Dawn"
        ;;
    build|universal)
        if [[ "${1:-build}" == universal ]]; then
            for cpu in arm64 x86_64; do
                "${compile[@]}" -target "$cpu-apple-macos$minimum" -Osize -whole-module-optimization Sources/*.swift -o "$stage/$cpu"
            done
            xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$app/Contents/MacOS/Dawn"
        else
            "${compile[@]}" -target "$(uname -m)-apple-macos$minimum" Sources/*.swift -o "$app/Contents/MacOS/Dawn"
        fi
        codesign --force --sign - "$app"
        codesign --verify --strict "$app"
        if [[ -e ".build/Dawn Chorus.app" ]]; then
            mv ".build/Dawn Chorus.app" "$stage/previous.app"
        fi
        mv "$app" .build/
        echo "Built .build/Dawn Chorus.app"
        ;;
    *) echo "Usage: ./build.sh [build|universal|test]" >&2; exit 2 ;;
esac
