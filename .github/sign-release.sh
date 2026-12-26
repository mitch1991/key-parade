#!/bin/bash
set -euo pipefail
for name in MACOS_CERT_P12 MACOS_CERT_PASSWORD NOTARY_APPLE_ID NOTARY_PASSWORD NOTARY_TEAM_ID VERSION; do
    if [[ -z "${!name:-}" ]]; then
        echo "::error::Missing $name"
        exit 1
    fi
done

app="Key Parade.app"
temp=$(mktemp -d "$RUNNER_TEMP/key-parade.XXXXXX")
kc="$temp/signing.keychain-db"
cleanup() {
    security delete-keychain "$kc" 2>/dev/null || true
    rm -rf "$temp"
}
trap cleanup EXIT
umask 077
password=$(openssl rand -hex 32)
security create-keychain -p "$password" "$kc"
security set-keychain-settings -lut 3600 "$kc"
security unlock-keychain -p "$password" "$kc"
printf '%s' "$MACOS_CERT_P12" | base64 -D > "$temp/cert.p12"
security import "$temp/cert.p12" -k "$kc" -P "$MACOS_CERT_PASSWORD" -T /usr/bin/codesign
rm "$temp/cert.p12"
unset MACOS_CERT_P12 MACOS_CERT_PASSWORD
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$kc" >/dev/null
curl -fsSL --retry 3 https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer -o "$temp/intermediate.cer"
security import "$temp/intermediate.cer" -k "$kc" || security find-certificate -c "Developer ID Certification Authority" "$kc" >/dev/null
security list-keychains -d user -s "$kc" "$HOME/Library/Keychains/login.keychain-db"
identity=$(security find-identity -v -p codesigning "$kc" | awk -v team="($NOTARY_TEAM_ID)" '/Developer ID Application:/ && index($0, team) {print $2}')
if ! [[ "$identity" =~ ^[A-Fa-f0-9]{40}$ ]]; then
    echo "::error::Expected one valid Developer ID Application identity for the configured team"
    exit 1
fi
codesign --force --options runtime --timestamp --keychain "$kc" --sign "$identity" "$app"
codesign --verify --deep --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$temp/submission.zip"
xcrun notarytool submit "$temp/submission.zip" --apple-id "$NOTARY_APPLE_ID" \
    --password "$NOTARY_PASSWORD" --team-id "$NOTARY_TEAM_ID" --wait --timeout 30m
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose "$app"
mkdir -p dist
archive="Key-Parade-$VERSION-universal.zip"
ditto -c -k --keepParent "$app" "dist/$archive"
"$app/Contents/MacOS/KeyParade" --verify-update-archive "dist/$archive"
cd dist
shasum -a 256 "$archive" > "$archive.sha256"
