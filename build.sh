#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${OUTPUT_DIR:-.}"
app="$out/Key Parade.app"
mkdir -p "$app/Contents/MacOS"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/key-parade-modules"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
compile() {
    xcrun swiftc -O -swift-version 5 -target "$1-apple-macosx13.0" Sources/*.swift -o "$tmp/$1"
}
if [[ ${UNIVERSAL:-0} == 1 ]]; then
    compile arm64
    compile x86_64
    xcrun lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$tmp/KeyParade"
    archs=$(xcrun lipo -archs "$tmp/KeyParade")
    echo "Built $archs"
    [[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
else
    compile "$(uname -m)"
    mv "$tmp/$(uname -m)" "$tmp/KeyParade"
fi
mv -f "$tmp/KeyParade" "$app/Contents/MacOS/KeyParade"
cp Info.plist "$app/Contents/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
