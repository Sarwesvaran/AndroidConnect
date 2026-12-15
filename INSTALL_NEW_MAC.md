# Android Connect 1.0.0 — validation build
Developed by SARVS Technologies.

This Apple Silicon candidate is an ad-hoc signed developer build. It is not notarized or self-contained. Tested previous version: MacBook Pro 14-inch M1 Pro and POCO F1. Other devices and OS versions are unverified. macOS 13 is the source deployment target, but the actual minimum OS is governed by the Homebrew libraries used to build the MTP helper. Build and test with compatible runtime versions before distributing.

1. Install Homebrew from https://brew.sh if needed. In Terminal run `brew install libmtp python`. No full Xcode or XcodeGen is needed merely to run the compiled application; Homebrew itself may require Command Line Tools. USB runtime library compatibility must be verified on each target Mac.
2. Download the published AndroidConnect-1.0.0-arm64.dmg or the signed ZIP from https://github.com/Sarwesvaran/AndroidConnect/releases. Verify the checksum from SHA256SUMS.txt if desired. Do not install from an unknown source.
3. Open the DMG and drag Android Connect to Applications (or unzip and copy the app). Eject the DMG. Open from Applications. If macOS blocks the non-notarized developer app, do not disable system-wide security. Production distribution needs a Developer ID signed and notarized build.
4. Unlock Android, plug in a data cable, choose File Transfer and press Connect. USB debugging is not required.
5. In Settings enable background monitoring if desired. Approve in System Settings > General > Login Items & Extensions. Test unplug/replug after quitting.
6. Direct Wi-Fi: both devices on the same trusted private network, start a session, scan QR code, send/receive and stop sharing when done. Direct Wi-Fi is unencrypted HTTP. NearDrop / LocalSend remain optional companion integrations and require their own installation; LocalSend CLI is needed for integrated sending.
7. Enable automatic checks in Settings. Finish all transfers before accepting updates. Sparkle verifies the signed ZIP and handles installation and temporary update files. The DMG is for manual installation, not the appcast enclosure.

A dependency-free public release still needs bundled/compatible libmtp/libusb and Python (or a native Wi-Fi server), applicable license compliance, Developer ID signing, notarization and a clean-Mac acceptance test.
