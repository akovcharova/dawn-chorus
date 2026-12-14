#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p data/photos
temp=$(mktemp -d data/photos/.fetch.XXXXXXXX)
trap 'rm -rf -- "${temp:?}"' EXIT
while read -r id url; do
    [[ "$id" =~ ^[0-9]+$ && "$url" == https://upload.wikimedia.org/wikipedia/commons/* ]] || exit 1
    target="data/photos/$id.jpg"
    [[ -f "$target" ]] && continue
    echo "Downloading $target"
    curl -fsSL --proto '=https' --retry 2 --max-time 90 -A 'DawnChorus/1.2 (macOS; local bird guide)' "$url" -o "$temp/original.jpg"
    sips -Z 1400 "$temp/original.jpg" --out "$temp/resized.jpg" >/dev/null
    mv -n "$temp/resized.jpg" "$target"
    sleep 5
done < photos.txt
