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

# Android Connect 1.0.0 release candidate

See [RELEASE_GUIDE.md](RELEASE_GUIDE.md) for the first public validation release and [INSTALL_NEW_MAC.md](INSTALL_NEW_MAC.md) for developer installation requirements. Existing historical development notes follow.

# V0.1.12 stability diagnostic preview

Merge into the existing Git checkout; preserve Config/Info.plist (same template as V0.1.11), .git and the existing Sparkle key. Disable background monitoring in the old installed app before replacing it. Build with scripts/build.sh and install in /Applications. Enable monitoring again and approve in System Settings > General > Login Items & Extensions. Test USB detection with the phone unlocked and File Transfer selected, then unplug, quit and reconnect. For troubleshooting run scripts/diagnose-stability.sh. The updater requires a published Latest release with appcast.xml and its signed archive; drafts and Git tags alone do not work. Do not mark stable until both features have passed hardware tests.

# V0.1.11 pre-stable developer preview

Start with [TESTING.md](TESTING.md) for build, migration, installation and hardware tests. The original README below contains earlier release history. New in this build: regular-file Copy/Cut/Paste/Delete and an optional passive USB background LaunchAgent. The older statements that automatic monitoring is unimplemented apply only to the older versions. The original send/receive and Wi-Fi engines remain unchanged; a move between Android folders is implemented as a verified staged copy followed by deletion. Do not publish as stable until tested. Preserve the existing `Config/Info.plist` signing public key from your configured V0.1.10 checkout; see TESTING.md.

---

# Android Connect — macOS developer preview 0.1.10
Developed by SARVS Technologies. Native SwiftUI / AppKit app for macOS 13 or later, built for the Mac's current CPU architecture (Apple silicon or Intel). This is source code, not a precompiled/notarized application. Physical USB and Wi-Fi tests and macOS compilation remain to be performed.

## Build on your Mac
1. Install Xcode from the Mac App Store. Open it once and install the macOS platform / command-line tools. Run `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` if the full Xcode toolchain is not selected.
2. Install Homebrew from https://brew.sh if needed, then run:
   ```sh
   brew install xcodegen libmtp pkgconf
   ```
3. Extract this archive, open Terminal in the `AndroidConnect` folder, and run:
   ```sh
   chmod +x scripts/*.sh
   ./scripts/build.sh
   open 'dist/Android Connect.app'
   ```
   The script creates `AndroidConnect.xcodeproj`, an app in `dist/`, and an archive. Use the build script for a launchable app: it checks that the actual Sparkle.framework is embedded and, if necessary, copies it and re-signs the local app. No Apple developer account is needed for the local ad-hoc signed developer build. The app uses the Homebrew libmtp and libusb libraries at runtime; it is not yet self-contained. Install those prerequisites on any test Mac.

## USB file transfer
- Unlock the Android phone; attach a USB data cable; select **File transfer / Android Auto** rather than charging only. Close Android File Transfer, OpenMTP, Photos or other apps that claim MTP access.
- Click **Connect**. Select storage, double-click a folder or click its arrow, go back, search the current folder, select files and use **Save to Mac**. Use **Send to Android** to select local files for upload to the current directory.
- Multiple files are transferred serially. Transfer status is shown without blocking the UI; byte-level progress, cancellation, recursive folder transfers and automatic hotplug are not implemented yet. Reconnect if the device is unplugged or changes; the prototype targets a single connected MTP phone. USB debugging is not required. Existing same-name files are refused rather than overwritten; incomplete downloads are removed. Upload failures may leave partial files on the phone. Free space is refreshed on reconnect. Activity is session-only and records USB transfers only.
- Root uploads depend on device/libmtp support. If a phone refuses them, choose Downloads or another existing folder.

## Quick Share (wireless)
Android Connect uses the external NearDrop app for real Google Quick Share protocol communication. It is not built into this preview; its notifications, discovery, approval, and transfer dialogs remain in NearDrop. Download NearDrop from https://github.com/grishka/NearDrop/releases, move it to Applications, open it and grant network/notification permissions. Review its upstream security and installation guidance. Android Connect does not disable Gatekeeper or install it silently. If the sharing extension is hidden, enable it in macOS System Settings (search for Sharing Extensions) or use Finder > Share > NearDrop.

- Android → Mac: open NearDrop, then Android's native Share > Quick Share > your Mac; accept the macOS notification; files appear in Downloads.
- Mac → Android: select files in Android Connect > Quick Share > Share… > NearDrop. Open Quick Share's receive screen on Android or scan NearDrop's QR code. Both devices must be on the same Wi-Fi LAN; client isolation may break discovery. NearDrop is visible to devices on the network while running; quit it when not receiving. Bluetooth-only transfer, Wi-Fi Direct, Google contacts visibility and in-app wireless transfer progress are not supported.

## GitHub Releases and secure self-updates
Sparkle 2 is included via Swift Package Manager. It handles appcast checks, signed download verification, update staging, replacement, relaunch and temporary update cleanup. No unverified GitHub ZIP is executed. It is disabled until the release feed and EdDSA public key are configured. A GitHub repository is not created by this source archive.

1. Create a public GitHub repository, e.g. `YOUR_ACCOUNT/AndroidConnect`. Build once so Sparkle is resolved. Locate its tools under `build/Derived/SourcePackages/artifacts/sparkle/Sparkle/bin` (path may vary; use `find build/Derived -name generate_keys`). Run `generate_keys` on your Mac and keep its private key securely in the Keychain. Do not commit it. Copy its public key.
2. Run `./scripts/configure-updates.sh YOUR_ACCOUNT/AndroidConnect YOUR_PUBLIC_ED_KEY` and rebuild. Place this configured initial app in Applications. It points at `https://github.com/YOUR_ACCOUNT/AndroidConnect/releases/latest/download/appcast.xml`.
3. For the next version, increase both `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`. Build. For a public production release, properly sign the app and all nested code with Developer ID, bundle native libraries (respecting their licenses), notarize, staple and create a fresh ZIP **before** signing the archive with Sparkle. See https://sparkle-project.org/documentation/ and Apple's notarization guide. The local script uses ad-hoc signing only; it is not a distribution pipeline.
4. Create a release tag (e.g. `v0.2.0`) and copy the final archive to `AndroidConnect-0.2.0-macOS.zip`. Use Sparkle `sign_update` on that exact ZIP. Its output supplies the `sparkle:edSignature` and `length`. Edit `Config/appcast.example.xml` to set the actual version, build number, download URL, signature and length. Rename the result `appcast.xml`. Upload the ZIP and appcast as assets on the same GitHub release and publish it as latest (not prerelease). Never change the signed ZIP afterwards.
5. On the previous configured app choose Settings > Check for Updates or the app menu. Sparkle shows the release, downloads to its own temporary cache, verifies the signature, installs and relaunches with normal Sparkle cleanup. Test this flow end-to-end with signed builds; not tested here. Keep a backup of the original app. Sparkle may reject updates when signing identities change or the app cannot be replaced. Use proper consistent Developer ID signing for distributed builds.

## Architecture
- `Sources/App.swift`: native dashboard, browser, session activity, settings, About.
- `Sources/MTP.swift` + `Helper/mtp.c`: serialized commands to a persistent background libmtp process, JSON results, file integrity/overwrite checks.
- `Sources/Wireless.swift`: NearDrop launch, macOS share picker, receive workflow.
- `scripts/`: local build and update feed configuration.
- `Resources/`: supplied logo and derived Dock icon.

## Before distribution
Test Intel and Apple silicon builds, USB reconnect, folder enumeration on multiple Android brands, large files, interrupted transfers, duplicate names, permission prompts, Quick Share send and receive, and Sparkle signed updates. Add automatic device monitoring, persistent device identity, cancellation and per-file progress, integration of the upstream Quick Share engine if a single app is required, and universal/self-contained notarized builds. Retain upstream license notices: libmtp (LGPL), libusb (LGPL), NearDrop (Unlicense), Sparkle (MIT and bundled components). Review licenses for any redistributed components. Android Connect is independent, not an official Google or Apple product.

## 0.1.1 build hotfix
- Fixes the reported XcodeGen copy phase for the missing `Sparkle-product` by disabling the explicit package embed instruction. The build script checks/copies the actual `Sparkle.framework` and verifies the final signature.
- Selects the current Mac architecture explicitly and saves compiler output to `build/build.log`.
- Cleans up the misleading-indentation warning in the MTP helper. The Homebrew libmtp deployment-target warning may remain; a library built for macOS 27 is not guaranteed to work on macOS 13. This is still a local developer build.
- Tested source syntax and archive structure only, not macOS compilation. If upgrading an existing checkout, preserve any configured feed URL and public signing key in Config/Info.plist. Extract into a new folder to avoid stale project/build products.

## 0.1.2 packaging hotfix
- V0.1.1 compiled successfully on the user's Apple silicon Mac; its final ad-hoc code-signing step failed with the resource fork/Finder information error.
- Build now clears extended attributes from project-owned resources and stages the compiled bundle using metadata-free copies. The packaging script clears extended attributes before signing, signs the helper and Sparkle before the enclosing app, verifies signatures and creates the ZIP. Packaging output is saved to `build/package.log` when invoked by the build script.
- To recover an existing V0.1.1 build without recompiling, copy `scripts/package-app.sh` into that project's scripts folder, then run `bash scripts/package-app.sh` from the project root. This does not change the compiled app version. No source files or update settings need to be replaced for this recovery.
- For a full V0.1.2 build use the usual build instructions. Signing is local ad-hoc only; no Developer ID or notarization. Shell syntax and archive integrity checked on Linux; macOS signing and phone tests remain unverified.
- If signing still fails, run `xattr -lr "build/Derived/Build/Products/Release/Android Connect.app"` and retain `build/package.log` for troubleshooting. Avoid opening generated bundles with Finder's Show Package Contents before signing.

## 0.1.3 local startup hotfix
- The 0.1.2 package enabled Hardened Runtime with ad-hoc signing. Sparkle documents that this combination can prevent library loading. The screenshot alone does not establish the precise launch failure.
- Local Xcode and packaging settings now omit Hardened Runtime; final app signing explicitly uses `--options 0`. Nested Sparkle helpers retain their original signatures rather than being recursively re-signed. Deep verification remains enabled.
- This is for local development only. Do not distribute this ad-hoc build as a notarized production release; use consistent Developer ID signing and Hardened Runtime for distribution.
- If the app still fails to open, run `scripts/diagnose-launch.sh` from the project root and share the resulting terminal output and `build/launch.log`. A successful launch leaves the command running until the app closes.
- Shell syntax and ZIP integrity validated on Linux. Launch not verified on macOS.

## 0.1.4 build-stage signing hotfix
- The reported 0.1.3 error occurs in Xcode CodeSign, before package-app.sh. The excerpt does not include the underlying codesign error.
- The local build explicitly disables Xcode signing, does a clean build, and signs only the staged complete application. The MTP helper is signed during packaging, not while Xcode is building.
- The staging directory is outside the project; the app is copied without resource forks or extended attributes. Valid upstream Sparkle signatures are retained; final signatures are verified before and after copying.
- Run `./scripts/build.sh` from the project root, then `open "dist/Android Connect.app"`. If a failure occurs, retain build/build.log and build/package.log (if packaging ran). For launch failures run `./scripts/diagnose-launch.sh`.
- To produce a release, override CODE_SIGNING_ALLOWED and CODE_SIGNING_REQUIRED appropriately and use a separate Developer ID signing/notarization process with Hardened Runtime enabled. This script is local development only.
- Shell syntax, configuration and archive integrity checked; no macOS SDK or hardware testing performed here.

## 0.1.5 USB connection hotfix
- Uses explicit raw-device discovery and uncached MTP open, rather than caching every file on each helper launch. Only one MTP device may be connected.
- A 40-second watchdog bounds discovery/open/storage/folder enumeration and transfer preflight. File transfers themselves are not subject to that short deadline; session close has its own 15-second watchdog. A forced timeout may require unplugging and reconnecting the phone.
- JSON stdout and diagnostic stderr use separate temporary files to avoid pipe EOF stalls. Failure alerts include the last helper stages and exit status. The browser distinguishes initial discovery from reading the root folder.
- For troubleshooting, quit Android Connect and other MTP apps, unlock the phone, choose USB File Transfer, and run `./scripts/diagnose-usb.sh`. Send `build/usb.log` if it fails; it may contain your phone name, so redact if desired. `system_profiler SPUSBDataType` separately checks whether macOS sees the USB device; redact serial numbers before sharing.
- The existing per-operation USB session model and Homebrew dependencies remain; the actual cause on the user's Android device has not yet been confirmed. Wireless and update architecture unchanged. Mac SDK and real device testing remain necessary.

## 0.1.6 persistent USB session
- The reported screenshots show discovery and storage enumeration succeeded intermittently, followed by PTP 02ff / 02fe errors and no-device discovery. The per-operation open/close model was a plausible source of instability, not a confirmed hardware diagnosis.
- Connect now starts one uncached MTP session. Browse, upload, download and refresh use that same session. Disconnect closes it; closing the app closes the command pipe. Failed helper operations close the session and clear stale browser state; reconnect explicitly before retrying. Uploads are never retried automatically, because an interrupted upload could have created a remote file.
- The command watchdog is 90 seconds for connection/metadata and 120 seconds without transfer progress; close has a 15-second watchdog. No timeout applies while waiting for the next command.
- Run `./scripts/diagnose-usb.sh` after quitting the app for a read-only, single-session test of storage, root listing twice, and a standard subfolder. The script requires Python 3 (no external packages). It saves `build/usb.log`.
- Test with an unlocked phone directly attached to the Mac, File Transfer selected, and other MTP apps closed. If the phone is configured for MTP+ADB, temporarily disable USB debugging as a diagnostic (not a prerequisite). If errors persist, test with another data cable or an independent MTP app; quit it before returning to Android Connect.
- Linux verification: Swift MTP actor type check, SwiftUI source parse, shell syntax, C compilation and end-to-end command/transfer/reconnect tests against a mock libmtp implementation. Actual libmtp compilation on macOS, USB protocol behavior on a physical phone and macOS launch remain unverified. The mock does not simulate Android firmware, libusb or real transfer timing. No changes to wireless or updater engines or the V0.1.4 signing workflow.

## V0.1.7 — Direct Wi-Fi developer preview

The V0.1.6 persistent USB MTP implementation and build/package scripts are unchanged. Wireless Transfer now has two modes: Direct Wi-Fi (built-in browser portal using Python 3 standard library) and Quick Share / NearDrop (existing companion). Direct Wi-Fi is not the Google Quick Share protocol.

1. Ensure Python 3.8+ is installed at `/opt/homebrew/bin/python3`, `/usr/local/bin/python3` or `/usr/bin/python3` (`brew install python` if needed).
2. Build using the same scripts as V0.1.6. Connect Mac and Android to a trusted private Wi-Fi LAN, or connect Mac to the phone hotspot if client communication is allowed. Disable VPN if the wrong address is detected. Allow local network access or incoming connections if macOS asks.
3. Open Wireless Transfer > Direct Wi-Fi. Choose Mac files (optional), choose a destination folder and Start Wi-Fi session. Scan QR with Android camera or enter the URL manually in Chrome. The Mac's IPv4 address can be manually entered if automatic route lookup selects the wrong interface.
4. Tap the download link(s) on Android. To send to Mac, select files and tap Send to Mac. Default destination is `~/Downloads/Android Connect`. Duplicate filenames get a new numbered suffix. The limit for uploads is 20 GiB per file; performance and large-file compatibility need real device testing.
5. Stop sharing when finished. Leaving the Direct Wi-Fi screen stops the server. Stopping during transfer interrupts it; a partially received hidden temporary file may remain after abrupt shutdown. No background or cloud service is involved. Keep the Mac awake while transferring.

Security: random session URL, specific IPv4 bind, selected files only, origin/host validation and safe filenames. **HTTP is NOT encrypted.** Use only a trusted LAN; keep the link private; do not forward ports or transfer sensitive files on this preview. There is no automatic per-file Mac approval. No transfer resumption yet. The Mac's wireless activity history is not yet integrated. A Python dependency remains; standalone embedded engine and TLS are future work.

Validation: `python3 tests/test-wifi.py` exercises the server over loopback; `swiftc -frontend -parse Sources/*.swift` checks Swift syntax only. macOS SDK compilation, QR display and Android browser transfer still require device testing.


## V0.1.8 — Wireless UI and LocalSend integration

User confirmed V0.1.6 bidirectional USB transfer and V0.1.7 Direct Wi-Fi working on their devices. The USB engine, USB browser model, signing scripts, updater and browser transfer protocol are unchanged. The wireless UI has three method cards, a session status/QR panel, separate file and receiving panels, per-file removal/size display, and updated light/dark mobile portal styling.

NearDrop: version 2.2.2 fixes the upstream issue where visible devices could not be clicked (https://github.com/grishka/NearDrop/releases). The app shows the installed version when found in Applications and links to the upstream releases. Quit older NearDrop before replacing it; open the new app and allow local network access. Alternatively use the QR code in NearDrop. Android Connect cannot repair or control NearDrop's external share dialog.

LocalSend: install official LocalSend on Android and optionally the Mac (https://localsend.org/download). Use the Mac app to receive, or use its macOS share extension for sending (enable it in System Settings if missing). The new optional direct-send control runs the official CLI, not a reimplementation: `brew update && brew install localsend-cli`. Enter the phone's exact LocalSend alias or IPv4 address, choose files and click Send. Approve on Android. Output is displayed and a Stop button terminates the CLI; no auto-retry. Use the companion UI if the receiver requires interactive PIN entry. LocalSend encryption should remain enabled. No native incoming LocalSend engine, in-app discovery list or byte-progress UI in this release. Keep both devices on the same Wi-Fi network and permit local network access. The CLI is optional, never installed automatically. Its availability depends on Homebrew and installed version.

Test in order: 1) USB send/receive (regression); 2) Direct Wi-Fi QR, send/receive and filename collisions; 3) NearDrop 2.2.2 device click or QR; 4) LocalSend companion receive; 5) direct CLI send by IP, then by exact alias. Actual macOS build, LocalSend CLI interoperability and physical transfers need testing. Source syntax and loopback browser regression tests are the only new automated checks; no hardware is attached here. Direct Wi-Fi remains unencrypted HTTP on trusted networks only. Changing away from Direct Wi-Fi stops that session; switching away from LocalSend cancels any running CLI send. Preserve configured Sparkle feed/key when moving to a fresh source folder.

## V0.1.9 — GitHub Releases and nearby LocalSend devices

See [GITHUB_RELEASES.md](GITHUB_RELEASES.md) for key generation, feed setup, signed archive generation, draft publishing and update testing. No GitHub repository is assumed; the feed stays disabled until setup is run. This release is a local arm64 developer build, not a notarized standalone distribution.

In Wireless Transfer > LocalSend, choose Find devices, then refresh the LocalSend Send tab on Android within 10 seconds. The listener lists compatible HTTPS/default-port LAN announcements; tap a device card to fill its IP, select files and Send. If no announcements arrive, enter the phone IP manually. The official CLI remains required for sending; incoming LocalSend files still use the Mac companion. Direct Wi-Fi and USB engines are unchanged.

## V0.1.10 — brand and update experience

New icon, automatic checks and update alert with formatted release notes, confirmation-driven installation, installation instructions, and current-version changelog in Settings. The feed points to `https://github.com/Sarwesvaran/AndroidConnect/releases/latest/download/appcast.xml`; configure a real Sparkle public key before building the first update-enabled app. See [GITHUB_RELEASES.md](GITHUB_RELEASES.md) for complete publishing instructions, including reuse of the previous signing key. No repository creation or publication is performed by this source distribution. Existing USB, Wi-Fi and LocalSend engines are unchanged.
