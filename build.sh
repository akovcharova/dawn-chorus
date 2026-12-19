#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# Stage fresh resources so switching build modes never leaves stale audio.
mkdir -p .build
stage=$(mktemp -d .build/stage.XXXXXXXX)
trap 'rm -rf -- "${stage:?}"' EXIT
app="$stage/Dawn Chorus.app"
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
cp Resources/birds.json Resources/mnemonics.json Resources/Dawn.icns "$resources/"
compile=(xcrun swiftc -module-cache-path .build/ModuleCache -parse-as-library)
case "${1:-build}" in
    test)
        sources=()
        for src in Sources/*.swift; do
            [[ "$src" == Sources/Dawn.swift ]] || sources+=("$src")
        done
        "${compile[@]}" "${sources[@]}" Tests/Checks.swift -o "$app/Contents/MacOS/Dawn"
        "$app/Contents/MacOS/Dawn"
        ;;
    build)
        "${compile[@]}" Sources/*.swift -o "$app/Contents/MacOS/Dawn"
        codesign --force --sign - "$app"
        codesign --verify --strict "$app"
        if [[ -e ".build/Dawn Chorus.app" ]]; then
            mv ".build/Dawn Chorus.app" "$stage/previous.app"
        fi
        mv "$app" .build/
        echo "Built .build/Dawn Chorus.app"
        ;;
    *) echo "Usage: ./build.sh [build|test]" >&2; exit 2 ;;
esac
