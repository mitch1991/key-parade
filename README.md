# Key Parade

Key Parade is a macOS keyboard playground that works offline. Press a key or click to make musical notes, colorful letters and shapes in 18 illustrated worlds. Choose a world, adjust how long the shapes stay visible, or turn off sound, motion or the idle demo. Choose from free play, learning modes, interactive mini-games and Calm mode. Adjust the sound theme, voice and volume, and optionally set a 5, 10 or 20 minute play limit. Preferences are saved locally. A play limit returns the Mac to normal typing, so only enable it with an adult nearby.

![Original twelve Key Parade worlds](Worlds.png)

## What's new in 1.4.0

- Choose English, Serbian (Latin), Serbian (Cyrillic), or Arabic under Learning language. Letters, numbers, animal and color names, match prompts, counting and child-facing game messages use the selected language; parent setup and safety controls remain in English.
- Serbian includes all 30 alphabet letters, including LJ, NJ and DŽ as single letters. Arabic includes all 28 letters and Arabic-Indic numerals. Learning modes map physical keys to the selected alphabet (the Serbian learning layout additionally maps Q/W/X positions to digraphs). No system keyboard layout changes are required.
- My Name remembers separate nicknames locally; enter Arabic names in Arabic script. Existing English names are preserved.
- Spoken lessons use matching installed macOS voices offline. If a Serbian voice is unavailable, an explicitly labeled optional Croatian voice reads Serbian vocabulary in Latin script; this is approximate pronunciation, not native Serbian speech. Disable the fallback if preferred. If no suitable voice exists, visual lessons and sound effects remain available. Install supported voices in macOS settings and relaunch to refresh the voice list.
- The automatic updater and keyboard safety mechanisms are unchanged.

## What's new in 1.3.0

- Six illustrated worlds: Farm, Construction, Candyland, Train Town, Beach and Christmas Village. The original worlds also have new moving characters, vehicles, clouds, swaying plants, fish, rockets, and other scene-specific ambient details. The same renderer runs in home previews and play; turning Motion off freezes all world animation.
- Find the Animal and Find the Color & Shape: match one of three choices using the mouse or number keys 1–3. Visual samples and optional spoken prompts help pre-readers; mistakes never reduce the score.
- Little Musician: ten playable piano keys with sound and note highlights. Use A S D F G H J K L ; or any other key to play notes. Musical themes use the existing original synthesized sound bank.
- Balloon Pop: six drifting balloons to click, or press any key to pop one. Balloons respawn; with Motion off, targets stay stationary.
- Counting: add one friend per press, count aloud if voice is enabled, and cycle from one through ten. During rapid presses, speech catches up to the latest number rather than queuing a long backlog.
- Calm Mode: slower scenery, gentler colors and pop animations, fewer simultaneous pops, no mouse sparkles or celebrations, and sound limited to 25% of application volume.
- The existing exit hold, optional PIN, session limits, fail-safe keyboard interception and automatic updates remain unchanged. Mini-games still require adult supervision.

## What's new in 1.2.0

- Choose from illustrated cards for all 12 worlds, with a live preview of the selected scene. Day / Night switches by local time; Surprise Me previews a random next world and reselects after each session. Optional world rotation changes worlds every 30 seconds, 1, 2 or 5 minutes.
- Learning activities: Alphabet and Numbers pronounce the displayed character; Animals shows a named animal and plays its matching stylized call; Colors shows the actual color and name; My Name cycles through the letters of the nickname entered by a parent. Speech uses the Mac's available English voice and can be disabled. Audio and play stay offline. The name is saved locally only.
- Original synthesized bells, piano-like tones, xylophone and animal-like calls. These are playful synthesized sounds, not recordings of real instruments or animals.
- Mouse sparkles, clickable world friends and a gentle celebration every 25 pops can each be disabled. Motion off freezes animated scenery and disables sparkles.
- Optional four-digit parent exit PIN: hold HOLD for two seconds, then click the on-screen keypad. The app stores a salted PIN hash locally. The PIN is a convenience barrier, not a secure lock. Focus loss, interception failure, sleep and session limits still stop play. If forgotten, hold the emergency exit on the keypad for ten seconds.

## Install

Requires macOS 13 or later on Apple silicon or Intel. Download the universal ZIP from [GitHub Releases](https://github.com/mitch1991/key-parade/releases) when available, unzip it, and move **Key Parade.app** to Applications. You can also build from source below.

Open **Key Parade.app**. Click **Enable Accessibility**, then enable Key Parade in System Settings → Privacy & Security → Accessibility. If missing, add the app with the + button. Return to the app and click **Start**. If macOS still denies access, quit and reopen it.

Hold the primary mouse or trackpad button inside **HOLD** at the upper left of the play display for two uninterrupted seconds. Moving outside or releasing early cancels. If a parent PIN is enabled, use the mouse keypad to complete the normal exit. Other connected screens are covered during play. Quit from the setup screen with Command-Q.

## Automatic updates

Starting with version 1.1.0, signed releases check the public GitHub release feed on launch and at most hourly while the setup screen is open. An available newer stable release is downloaded and verified against its SHA-256 checksum, the installed app’s Developer ID team and bundle identifier, and Gatekeeper. The update replaces the app atomically on normal quit; reopen it to use the new version. You can also click **Install & Quit** when an update is ready. No update installs while the keyboard is intercepted.

Automatic checks are enabled by default; turn off **Automatic updates** to cancel them and discard any staged update. **Check now** remains available for a manual check and installation. These checks need internet access, but gameplay does not. Ad hoc development builds cannot self-update. If the installed application is on a read-only volume or cannot be replaced, use the Releases link and install the notarized ZIP manually. Existing versions before 1.1.0 need a one-time manual upgrade.

## Before handing over the keyboard

Save open work and check the mouse works. With an adult present, try Command-Space, Command-Tab, Command-Q, Command-Option-Escape, Escape, the function row and any custom shortcuts. Check that play stays active and nothing else opens. Confirm the hold gesture restores normal typing. Repeat after macOS updates or changing keyboard utilities.

The app uses macOS kiosk presentation options and a filtering Quartz session event tap while playing. It discards ordinary keyboard events and media-key messages after using key codes for visuals and notes. It uses physical key positions with an alphabet-specific learning map. No typing history is collected; play works without a network service, login item or system settings changes beyond granting Accessibility access.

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

The release job signs with hardened runtime and a timestamp, submits to Apple, staples and validates the ticket, then checks Gatekeeper. Only a verified build is published with a SHA-256 checksum. The updater expects the existing versioned universal ZIP and its matching .sha256 asset, so keep those names unchanged. The signing job also exercises the updater’s extraction, Developer ID and Gatekeeper checks against the exact signed release ZIP before publishing. Test an upgrade from the previous signed version before publishing broadly. Protect main and release tags, and review workflow changes before merging.
