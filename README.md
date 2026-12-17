# Key Parade

Key Parade is an offline macOS keyboard playground. Press a key or click to make musical notes, colorful letters and shapes in 12 illustrated worlds. Choose a world, adjust how long the shapes stay visible, or turn off sound, motion or the idle demo.

![All twelve Key Parade worlds](Worlds.png)

## Install

Requires macOS 13 or later on Apple silicon or Intel. Download the universal ZIP from [GitHub Releases](https://github.com/mitch1991/key-parade/releases) when available, unzip it, and move **Key Parade.app** to Applications. You can also build from source below.

Open **Key Parade.app**. Click **Enable Accessibility**, then enable Key Parade in System Settings → Privacy & Security → Accessibility. If missing, add the app with the + button. Return to the app and click **Start**. If macOS still denies access, quit and reopen it.

Hold the primary mouse or trackpad button inside **HOLD** at the upper left of the play display for two uninterrupted seconds. Moving outside or releasing early cancels. Other connected screens are covered during play. Quit from the setup screen with Command-Q.

## Before handing over the keyboard

Save open work and check the mouse works. With an adult present, try Command-Space, Command-Tab, Command-Q, Command-Option-Escape, Escape, the function row and any custom shortcuts. Check that play stays active and nothing else opens. Confirm the hold gesture restores normal typing. Repeat after macOS updates or changing keyboard utilities.

The app uses macOS kiosk presentation options and a filtering Quartz session event tap while playing. It discards ordinary keyboard events and media-key messages after using key codes for visuals and notes. It uses US physical key positions. No typing history, network service, login item or system settings changes are required beyond granting Accessibility access.

macOS may still process protected shortcuts, hardware controls, Touch ID, power, trackpad gestures or events handled earlier by other software. This is a supervised toy. If focus, event interception or display availability is lost, play can stop automatically and normal input can resume. If the mouse disconnects, reconnect it. If the app hangs, macOS can disable the event tap. Ending the process also removes the tap.

## Development

Run from this folder with Xcode Command Line Tools installed.

```sh
bash build.sh
'./Key Parade.app/Contents/MacOS/KeyParade' --self-test
'./Key Parade.app/Contents/MacOS/KeyParade' --smoke-test
```

The smoke test requires a graphical login. Neither test captures input. The local build uses an ad hoc signature. After rebuilding you may need to remove and re-add Key Parade in Accessibility.

## Publishing a release

Pushes to main and pull requests build and test both architectures without using signing secrets. Tests run on the native architecture of the GitHub-hosted Mac.

### Maintainer setup on macOS

Review and double-click [setup-signing.command](setup-signing.command) in Finder. It targets **mitch1991/key-parade** and requires GitHub CLI, Xcode with notarytool, and a matching Developer ID Application certificate and private key. The helper looks for `developer_id.cer` (DER) and `developer_id.key` (PEM) in `~/.config/key-parade/signing`. To reuse an existing folder without copying the key, run `git config --local keyparade.signingDir "/absolute/path/to/signing-folder"` from this checkout. Run `./setup-signing.command --check` for a certificate-only preflight.

Confirm the destination, sign in at [Apple Account](https://account.apple.com/) in the browser and create an app-specific password under **Sign-In and Security**. Enter the email and app-specific password in Terminal. Never enter your regular Apple password there. The helper checks notarization access and uploads the five secrets below, including a newly password-protected copy of the signing key. It does not publish a release. If an upload fails, rerun the setup before releasing.

### Manual configuration

Configure these [Actions repository secrets](https://github.com/mitch1991/key-parade/settings/secrets/actions) before releasing. Never commit credentials or paste them into an issue.

| Secret | Value |
| --- | --- |
| `MACOS_CERT_P12` | Base64 of a password-protected Developer ID Application .p12 export including its private key |
| `MACOS_CERT_PASSWORD` | Password used during export |
| `NOTARY_APPLE_ID` | Apple Account email for notarization |
| `NOTARY_PASSWORD` | Apple app-specific password |
| `NOTARY_TEAM_ID` | Developer team ID matching the certificate |

The workflow selects the Developer ID Application identity by team. To upload the certificate from a Mac with GitHub CLI, pipe it directly to GitHub.

```sh
base64 -i /path/to/DeveloperID.p12 | gh secret set MACOS_CERT_P12 --repo mitch1991/key-parade
```

Set a new three-part version in `CFBundleShortVersionString` and increment `CFBundleVersion` in Info.plist. After merging to main, run **Actions → Build and release → Run workflow** on main or push a matching tag such as `v1.0.0`. Use one trigger per release. Manual runs create the tag when publishing.

The release job signs with hardened runtime and a timestamp, submits to Apple, staples and validates the ticket, then checks Gatekeeper. Only a verified build is published with a SHA-256 checksum. Protect main and release tags, and review workflow changes before merging.
