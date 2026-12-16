#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

swift build --product VoidSweep "$@"
binary_directory="$(swift build "$@" --show-bin-path)"
app_directory="$project_root/dist/VoidSweep.app"

mkdir -p "$app_directory/Contents/MacOS" "$app_directory/Contents/Resources"
install -m 755 "$binary_directory/VoidSweep" "$app_directory/Contents/MacOS/VoidSweep"
install -m 644 "$project_root/scripts/Info.plist" "$app_directory/Contents/Info.plist"
install -m 644 "$project_root/scripts/VoidSweep.icns" "$app_directory/Contents/Resources/VoidSweep.icns"
install -m 644 "$project_root/LICENSE" "$app_directory/Contents/Resources/LICENSE"
/usr/bin/codesign --force --sign - "$app_directory"
printf '%s\n' "$app_directory"
