#!/bin/bash
set -eu
cd "$(dirname "$0")/.."

swift build --configuration release --product BarScan
bin_dir="$(swift build --configuration release --show-bin-path)"
app="$PWD/.build/BarScan.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/BarScan" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
printf 'Built %s\n' "$app"
