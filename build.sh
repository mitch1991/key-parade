#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${OUTPUT_DIR:-.}"
app="$out/Key Parade.app"
mkdir -p "$app/Contents/MacOS"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/key-parade-modules"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
icons="$tmp/AppIcon.iconset"
mkdir -p "$icons" "$app/Contents/Resources"
for size in 16 32 128 256 512; do
    for scale in 1 2; do
        pixels=$((size * scale))
        suffix=""
        if [[ $scale == 2 ]]; then suffix="@2x"; fi
        sips -z "$pixels" "$pixels" Assets/AppIcon.png \
            --out "$icons/icon_${size}x${size}${suffix}.png" >/dev/null
    done
done
if ! iconutil -c icns "$icons" -o "$app/Contents/Resources/AppIcon.icns"; then
    # iconutil can fail in restricted build environments. Package the same
    # generated PNG representations in a standard ICNS container instead.
    python3 - "$icons" "$app/Contents/Resources/AppIcon.icns" <<'PYICON'
import pathlib, struct, sys
source, output = map(pathlib.Path, sys.argv[1:])
entries = {
    "icp4": (16, 1), "ic11": (16, 2), "icp5": (32, 1), "ic12": (32, 2),
    "ic07": (128, 1), "ic13": (128, 2), "ic08": (256, 1), "ic14": (256, 2),
    "ic09": (512, 1), "ic10": (512, 2),
}
parts = []
for kind, (size, scale) in entries.items():
    suffix = "@2x" if scale == 2 else ""
    png = (source / f"icon_{size}x{size}{suffix}.png").read_bytes()
    assert png.startswith(b"\x89PNG\r\n\x1a\n")
    assert struct.unpack(">II", png[16:24]) == (size * scale, size * scale)
    parts.append(struct.pack(">4sI", kind.encode(), len(png) + 8) + png)
body = b"".join(parts)
output.write_bytes(struct.pack(">4sI", b"icns", len(body) + 8) + body)
PYICON
fi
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
