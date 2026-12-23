# Android Connect 1.0.1 — Testing the transfer monitor

This preview is based on the 1.0.0 source plus the previous release packaging fix. It does not change your Sparkle public key, Git repository, bundle identifier or background monitor service. **Do not delete your existing project.** The GitHub release is not published by this ZIP.

## Import into your project on your M1 Pro

1. Finish all transfers, stop Direct Wi-Fi sharing and quit Android Connect. In Terminal:
   ```sh
   cd ~/Documents/mine-project/AndroidConnect/AndroidConnect
   git status --short
   ```
   If you have uncommitted work, commit or back it up separately and review the merge before proceeding.
2. Download the source ZIP to Downloads. Extract into a temporary folder, preserving your existing configuration and Git history:
   ```sh
   TEMP_DIR="$(mktemp -d)"
   unzip ~/Downloads/AndroidConnect-v1.0.1-source.zip -d "$TEMP_DIR"
   rsync -av --exclude='.git/' --exclude='.gitignore' --exclude='Config/Info.plist' --exclude='build/' --exclude='dist/' "$TEMP_DIR/AndroidConnect/" ./
   git status --short
   git diff --stat
   ```
   Review the changes. If you use the separate feature-only patch instead, it is based on the v1.0.0 source *with* the existing packaging fix; the full source ZIP includes both. Do not apply both the ZIP and patch.
3. Build and launch locally:
   ```sh
   brew install libmtp libusb pkgconf xcodegen
   chmod +x scripts/*.sh
   ./scripts/build.sh
   open 'dist/Android Connect.app'
   ```
   Check About for 1.0.1. Do not replace the installed older version if you are planning to test the actual Sparkle update.

## Hardware verification

- Connect Android using File Transfer mode, then click Connect. Confirm the MTP device and negotiated link description appear. In Apple menu > System Settings > General > About > System Report > USB, check the same device's speed. Test a known USB 2.0 cable and known SuperSpeed cable/phone if available. A USB-C connector alone is not evidence of USB 3.x. An unavailable link rate is acceptable if macOS/libusb cannot report it.
- Send and save a disposable 500 MB+ file. Check that its exact name appears, the direction is correct, bytes/percentage increase, speed is shown after samples arrive, and ETA falls or changes with throughput. Confirm success only once the file operation is finished. Compare the copied file against its original.
- Select several files and confirm the current file number changes. Test a zero-byte file and a same-name collision. Unplug during a disposable transfer and confirm failure (no false completion). Existing MTP upload limitations remain: an interrupted upload may leave a partial file on Android.
- Copy and move disposable files between Android folders. Verify read/write/readback stages; after verification confirm successful move removes only the source. Test a collision and confirm originals are retained.
- Start Direct Wi-Fi on a trusted LAN. Download a large file from the phone browser and upload one to the Mac. In the Mac app check direction, per-file rates and estimated time, simultaneous transfers, completion and failure if the connection is interrupted. For sending, the Mac cannot confirm the Android browser has saved the file.
- Stop sharing and confirm active transfer rows report failure. NearDrop and LocalSend progress remains in the companion app.
- Recheck USB background auto-launch, Settings and About, and the signed update feed; do not regenerate the Sparkle key.

## Tests

```sh
bash tests/mock/run.sh
python3 tests/test-wifi.py
python3 tests/test-wifi-progress.py
python3 tests/test-release.py
```

The C helper mock (progress frames, negotiated-speed matching, persistent session), HTTP loopback progress (concurrent files, interrupted upload, empty file and cleanup), original Wi-Fi and release tests passed in a Linux environment. Swift compilation, Xcode signing and real USB/Android tests require macOS and were not run there.

## GitHub release after testing

Version 1.0.1, build 15, is higher than 1.0.0 build 14. Existing v1.0.0 and v0.1.10 tags and drafts need not be overwritten. If v1.0.1 already exists, inspect it rather than moving it. Commit your intended changes, preserve Config/Info.plist, and only create a new release when you are ready. See RELEASE_GUIDE.md for the complete signed-update workflow. It describes v1.0.0 historically; substitute v1.0.1 / build 15 where appropriate. Use the existing Sparkle signing tools and Keychain key.
