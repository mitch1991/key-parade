#!/bin/bash
# Run locally in macOS Terminal. Never run this from an unreviewed checkout.
set +x
set -euo pipefail
umask 077
ulimit -c 0
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin:$PATH"
unset GH_DEBUG DEBUG
repo=mitch1991/key-parade
cd "$(dirname "$0")"
dir=$(git config --local --get keyparade.signingDir 2>/dev/null || true)
dir=${KEY_PARADE_SIGNING_DIR:-${dir:-"$HOME/.config/key-parade/signing"}}
cert="$dir/developer_id.cer"
key="$dir/developer_id.key"
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

[[ -r "$cert" && -r "$key" ]] || fail "Expected developer_id.cer and developer_id.key in $dir."
subject=$(openssl x509 -inform DER -in "$cert" -noout -subject -nameopt multiline)
team=$(awk '$1=="organizationalUnitName" {print $3}' <<<"$subject")
[[ "$team" =~ ^[A-Z0-9]{10}$ && "$subject" == *"Developer ID Application:"* ]] ||
    fail "Expected a Developer ID Application certificate with a team ID."
openssl x509 -inform DER -in "$cert" -noout -checkend 0 >/dev/null ||
    fail "Developer ID certificate expired."
printf 'Key Parade — Developer ID team %s.\n' "$team"
if [[ ${1:-} == --check ]]; then
    echo "Certificate preflight passed. Private key and accounts were not accessed."
    exit 0
fi
[[ $# == 0 && -t 0 ]] || fail "Run in Terminal without arguments."
command -v gh >/dev/null || fail "Install GitHub CLI with brew install gh."
command -v expect >/dev/null || fail "The macOS expect utility is required."
xcrun --find notarytool >/dev/null || fail "Install Xcode and its command line tools."
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
    gh auth login --hostname github.com --web
fi
[[ "$(gh api "repos/$repo" --jq '.permissions.admin')" == true ]] ||
    fail "GitHub admin access required for $repo."
echo "This will set or replace five GitHub Actions secrets for $repo."
echo "The signing private key will be included in a password-protected certificate."
echo "Only proceed if you trust this repository and its workflows."
read -r -p "Continue? [y/N] " answer
[[ "$answer" == [yY] ]] || exit 0

# Use the system LibreSSL for a PKCS#12 compatible with macOS security import.
# Keep the random password and encoded bundle in this process, off disk and argv.
unset bundle pass appleID appPassword
pass=$(openssl rand -hex 32)
bundle=$(printf '%s\n' "$pass" | openssl pkcs12 -export \
    -in <(openssl x509 -inform DER -in "$cert") -inkey "$key" \
    -passout stdin | base64 | tr -d '\r\n') || fail "Could not package the certificate and matching key."
[[ -n "$bundle" ]] || fail "Empty signing bundle."

echo "Use your Apple Developer account. Never enter your normal Apple password here."
echo "At https://account.apple.com choose Sign-In and Security → App-Specific Passwords."
echo "Create one named Key Parade, or use an existing app-specific password."
open https://account.apple.com/ || true
# Keep credentials out of process arguments. Only report known error categories,
# never raw terminal output, which may include account or submission details.
verify_apple() {
    printf '%s\n' "$appPassword" | KP_EMAIL="$appleID" KP_TEAM="$team" expect -c '
        log_user 0
        set timeout 60
        gets stdin password
        spawn -noecho xcrun notarytool history --apple-id $env(KP_EMAIL) --team-id $env(KP_TEAM)
        expect {
            -re {[Pp]assword[^\r\n]*:} {send -- "$password\r"}
            timeout {exit 10}
            eof {exit 10}
        }
        unset password
        expect {
            timeout {exit 11}
            eof {
                set result [wait]
                if {[llength $result] == 4 && [lrange $result 2 3] eq "0 0"} {exit 0}
                set detail $expect_out(buffer)
                if {[regexp -nocase {401|invalid credentials|incorrect apple|authentication failed} $detail]} {exit 12}
                if {[regexp -nocase {403|not authorized|not a member|team id|team identifier} $detail]} {exit 13}
                if {[regexp -nocase {network|could not connect|timed out|offline|NSURLError|connection} $detail]} {exit 14}
                if {[regexp -nocase {agreement|contract} $detail]} {exit 15}
                exit 16
            }
        }
    '
}

while true; do
    read -r -p "Apple Account email: " appleID
    [[ "$appleID" == ?*@?*.* ]] || { echo "Enter the Apple Account email."; continue; }
    IFS= read -rs -p "App-specific password (xxxx-xxxx-xxxx-xxxx): " appPassword
    printf '\n'
    # Accept spaces, nonbreaking spaces, and hyphens added by the clipboard.
    appPassword=$(printf '%s' "$appPassword" | LC_ALL=C tr -d '[:space:]-' | sed 's/[  ‐‑–—]//g')
    if ! [[ "$appPassword" =~ ^[a-zA-Z0-9]{16}$ ]]; then
        echo "The pasted value must contain 16 letters or digits. Copy only the app-specific password."
        continue
    fi
    appPassword="${appPassword:0:4}-${appPassword:4:4}-${appPassword:8:4}-${appPassword:12:4}"
    echo "Checking notarization access with Apple…"
    if verify_apple; then
        echo "Apple verified notarization access."
        break
    else
        status=$?
    fi
    unset appPassword
    echo "No GitHub secrets were changed."
    case "$status" in
        10) fail "Xcode notarytool did not show its password prompt. Check xcrun notarytool --version." ;;
        11) fail "Apple did not respond within 60 seconds. Check connectivity and retry." ;;
        12) echo "Apple rejected the credentials (authentication). Check the account email and generate a fresh app-specific password for that account." ;;
        13) echo "Apple denied access to team $team. Use an account with Developer ID notarization access for this team." ;;
        14) fail "notarytool reported a network problem. Check your internet connection and VPN." ;;
        15) fail "Check for pending agreements at https://developer.apple.com/account/." ;;
        *) fail "Notarization check failed (code $status). For Apple's diagnostic, run xcrun notarytool history --team-id $team --apple-id YOUR_EMAIL and enter the app-specific password at its hidden prompt." ;;
    esac
    read -r -p "Try another login? [y/N] " answer
    [[ "$answer" == [yY] ]] || exit 1
done

upload() {
    printf 'Setting %s…\n' "$1"
    printf '%s' "$2" | gh secret set "$1" --repo "$repo" --app actions ||
        fail "Upload failed at $1. Some secrets may have changed. Rerun setup before releasing."
}
upload NOTARY_APPLE_ID "$appleID"
upload NOTARY_PASSWORD "$appPassword"
upload NOTARY_TEAM_ID "$team"
upload MACOS_CERT_PASSWORD "$pass"
upload MACOS_CERT_P12 "$bundle"
unset pass bundle appPassword appleID
echo "All five secrets configured. No release was triggered."
echo "https://github.com/$repo/actions/workflows/release.yml"
