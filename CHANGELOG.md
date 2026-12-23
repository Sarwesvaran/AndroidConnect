# Android Connect 1.0.1 — Transfer monitor preview

Developed by SARVS Technologies.

- Live file name, direction, per-file percentage, bytes transferred, smoothed recent throughput and estimated time remaining for USB MTP send and receive.
- Multi-file USB transfers show the current file number. Android copy/move displays read, write, readback and final verification stages; source deletion remains conditional on byte-for-byte verification.
- Detect the connected phone's negotiated USB link speed using libusb. USB 2.0 High-Speed (480 Mb/s), USB 3.x (5/10/20 Gb/s), legacy speeds and unavailable values are supported. This is the link rate rather than measured file throughput.
- Direct Wi-Fi HTTP transfers show individual progress for concurrent uploads/downloads and completed or failed status. Android download completion indicates bytes sent from the Mac, not confirmation of a saved file on the phone.
- The previous release packaging metadata fix is included. Existing logo, auto-launch, copy/cut/paste/delete, companion apps and Sparkle configuration are retained.

Quick Share/NearDrop and LocalSend companion transfers still display their own progress externally. ETA is approximate and remains unavailable until a usable speed sample is available. Physical device testing, Xcode build, production signing and installation/update testing are required before calling this a stable release.

See [TRANSFER_TESTING.md](TRANSFER_TESTING.md) for migration and tests. Historical material follows.

---

# Android Connect 1.0.0 — Release candidate
Developed by SARVS Technologies.

## USB file management
- Persistent USB MTP sessions for browsing and bidirectional file transfer.
- Copy, Cut, Paste and confirmed Delete for regular files. Moves verify the destination before removing the source.
- Optional background USB monitoring and automatic launch; the previous version's auto-launch was verified by the user on an M1 Pro MacBook Pro.

## Wireless transfer
- Direct Wi-Fi browser sharing in both directions with QR pairing on a trusted private network.
- NearDrop and LocalSend companion integrations retained; wireless compatibility depends on the device and companion versions.

## Software updates and installation
- Signed GitHub update archive, changelog, update notification and installation approval through Sparkle.
- Adds a developer-install DMG and public feed verification script for release testing.
- Existing update key, USB engine, Wi-Fi engine and background monitor preserved.

## Validation required
- End-to-end update installation and clean Mac installation are not yet verified. This Apple Silicon build uses external Homebrew runtime libraries and Python and is not Developer ID signed or notarized. Do not treat it as a dependency-free production release.

---

# Android Connect 0.1.12 — Stability diagnostic preview

## Software updates
- Adds Test update feed and an explicit HTTP/XML diagnostic before manual update checks in Settings. A missing public release is not a configured/healthy update service.
- Sparkle remains responsible for verification, download and installation. The existing repository and signing key must be retained.

## Background monitoring
- Searches USB registry ancestors for Android vendor properties and recognizes additional standard interface variants.
- Shows recent monitor heartbeat and compatible interface count, with a separate passive USB test and direct Login Items settings link.
- Retries unsuccessful launch requests while the matching interface is present; does not open an MTP session itself.
- Adds read-only scripts/diagnose-stability.sh for service, signature, USB and public feed checks.

## Retained behavior and limitations
- USB copy, move, delete, send, receive and all wireless engines are unchanged. Auto-launch still requires a compatible MTP interface and macOS background permission.
- No stable release has been published by this package. Real Mac compilation, SMAppService registration, Android detection and end-to-end signed update installation must be tested. Ad-hoc local signing and external Homebrew libraries are developer-build limitations.

---

# Android Connect changelog

# Android Connect 0.1.11 — Pre-stable test build

## USB file management
- Copy, Cut and Paste regular files between folders and accessible storage locations on the connected phone.
- Permanent Delete with a confirmation dialog and current-file metadata validation.
- Copy and Move use a temporary Mac directory and byte-for-byte destination readback. Move deletes the source only after verification. Same-name files are not overwritten.
- Pending selections are cleared on disconnect, reconnect or failed paste; successful operations appear in Activity.

## Background USB monitoring
- Optional checkbox in Settings to enable or disable a per-user macOS background LaunchAgent.
- Passive USB registry scanning detects likely Android MTP interfaces and opens the app when closed. The app attempts to connect on a monitor-triggered launch.
- No USB device is opened by the monitor. A phone left connected will not repeatedly reopen a manually quit app. Install in Applications and approve background activity if macOS asks.

## Retained features
- Persistent USB session, original Send to Android and Save to Mac operations, Direct Wi-Fi, Quick Share / NearDrop, LocalSend integration, branding and signed GitHub updates.
- Existing Sparkle signing key must be reused; the source template has no private key or personal public-key configuration.

## Test build limitations
- Regular files only: no recursive folder copy, move or deletion. Copies need local free space for two temporary copies of one file. A failed upload may leave a destination file; inspect it before retrying.
- USB auto-launch detection is heuristic and depends on the phone advertising MTP; charge-only mode is not supported. Some devices may not be recognized. macOS may require background permission.
- Apple Silicon developer build, not notarized or self-contained. macOS compilation, LaunchAgent behavior and physical USB tests for these new features remain unverified.

---

# Android Connect 0.1.10

## New in this release
- New Android Connect icon for the Dock, Finder, sidebar and About screen.
- GitHub update source preconfigured for Sarwesvaran/AndroidConnect.
- Automatic update checks at launch and hourly by default while running.
- Native update window with release notes, download progress and installation prompts.
- Installation guidance, automatic-check preference and a current-version changelog in Settings.
- Improved release notes formatting in the generated appcast.

## Retained features
- Persistent USB MTP send and receive, tested by the user in V0.1.6.
- Direct Wi-Fi browser transfer, tested by the user in V0.1.7.
- Quick Share via NearDrop and LocalSend CLI with experimental nearby discovery.

## Developer preview
- Install in Applications and finish transfers before updating.
- One-time Sparkle public key setup and a published signed GitHub release are required.
- Apple Silicon local developer release; Homebrew libmtp and Python 3 are still required. Not notarized. Actual macOS update installation remains unverified.

---

## 0.1.9
Android Connect 0.1.9 — developer preview (Apple Silicon).

- GitHub Releases setup, signed Sparkle update archive and generated appcast.
- LocalSend nearby-device discovery via LAN announcements, with clickable destinations and manual IP fallback.
- Existing persistent MTP USB and Direct Wi-Fi engines retained.
- LocalSend receiving still uses the companion app; Homebrew libmtp and Python 3 remain runtime prerequisites.
- Locally ad-hoc signed; not notarized. Test on your own Mac before sharing.

## 0.1.8
- Improved wireless UI; LocalSend companion and CLI sending.

## 0.1.7
- Direct Wi-Fi browser sharing.

## 0.1.6
- Persistent USB MTP session and bidirectional file transfer.
