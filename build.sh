#!/bin/zsh
set -euo pipefail

app_root="${0:A:h}"
app_bundle="$app_root/Don't Forget Me.app"
build_dir="$(mktemp -d "${TMPDIR:-/tmp/}dontforgetme-build.XXXXXX")"
trap 'rm -rf "$build_dir"' EXIT

xcrun swiftc -swift-version 5 -O -whole-module-optimization \
    -module-cache-path "$build_dir/ModuleCache" \
    -target "$(uname -m)-apple-macosx13.0" \
    -framework AppKit -framework SwiftUI \
    "$app_root"/Source/*.swift -o "$build_dir/DontForgetMe"
mkdir -p "$app_bundle/Contents/MacOS"
install -m 755 "$build_dir/DontForgetMe" "$app_bundle/Contents/MacOS/DontForgetMe"
cp "$app_root/Source/Info.plist" "$app_bundle/Contents/Info.plist"
codesign --force --sign - "$app_bundle"
print "Built: $app_bundle"
