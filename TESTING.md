# V0.1.12 diagnostic acceptance tests

- Disable background monitoring in V0.1.11 before replacing the app. Install V0.1.12 in /Applications, enable monitoring and approve background permission. Verify recent heartbeat and USB probe count while phone is unlocked in File Transfer mode. Disconnect phone, quit app, reconnect and verify app opens. Disable and repeat; app should remain closed. Re-enable, restart Mac and repeat.
- Test update feed in Settings. If there is no public Latest release, HTTP 404 is expected. Create a signed preview release, publish as Latest only if you want it available publicly, and check from an older configured app with the same public key. Do not label stable until download, verification, installation and relaunch succeed.
- Run scripts/diagnose-stability.sh if either feature fails. Review logs before sharing.

# Android Connect V0.1.11 — Pre-stable test guide
Developed by SARVS Technologies.

Target test machine: MacBook Pro 14-inch, Apple M1 Pro (user reported). This is source, not a signed/notarized production binary. Requires macOS 13+ APIs, full Xcode for building, Homebrew libmtp/libusb/pkgconf/xcodegen and Python 3 for Direct Wi-Fi. The actual minimum OS of Homebrew libraries depends on the build host.

## Build without replacing your Git checkout
1. Quit Android Connect. Extract this ZIP into a **new** directory. Do not delete the V0.1.10 repository, its `.git` directory, or the original Sparkle Keychain key.
2. Open Terminal in the new extracted `AndroidConnect` directory. If V0.1.10 was configured for updates, copy its existing `Config/Info.plist` before building. It contains the same plist schema; the new version comes from `project.yml`.
   ```bash
   cp ~/Documents/mine-project/AndroidConnect/AndroidConnect/Config/Info.plist Config/Info.plist
   chmod +x scripts/*.sh
   ./scripts/build.sh
   open dist
   ```
   Adjust the old checkout path if you moved it. Confirm `SUPublicEDKey` is nonempty if testing updates. Do not create a new signing key for every release.
3. Move the resulting `Android Connect.app` into `/Applications` (back up the old installed app and quit it first). Open from Applications. Background registration deliberately refuses to register from a temporary build folder.

## Hardware checklist (use disposable files)
- Connect an unlocked Android phone in File Transfer mode. Send a small text file and save it back to the Mac.
- Copy a test file in Download, navigate to Documents, Paste. Verify both originals and copies exist and open correctly.
- Cut a disposable file, navigate to a different folder, Paste, approve Move. Verify destination opens and source no longer exists.
- Attempt a copy into a folder with a file of the same name. Verify the existing file was not overwritten and source remains.
- Select a test file and press Delete; cancel first, then confirm and refresh. Verify it is gone. Do not test on important files.
- Try a multi-file copy or move. Verify each successful operation in Activity; a batch can partially complete if an individual file fails.
- Enable Settings > USB & background behavior. Approve background activity in macOS System Settings if required; Refresh status should report Enabled.
- Quit the main app, unplug USB, then reconnect an unlocked phone and select File Transfer. Wait for the next monitor scan (3 seconds nominal, plus USB enumeration and application launch). It should launch and try to connect. If the main app is already open, use Connect manually.
- Quit again while the same phone stays plugged in: it should not keep reopening. Reconnect to trigger a new launch. Test after logging out and back in.
- Disable the checkbox, quit, and reconnect; the app should not auto-launch.
- Test Direct Wi-Fi both directions. Test Quick Share or LocalSend if used.
- Verify About shows 0.1.11. Verify update configuration is retained. Do not publish as Latest until the build is approved.

## Diagnostics
- Build: `tail -n 60 build/build.log`
- Packaging: `tail -n 60 build/package.log`
- USB: quit app and run `./scripts/diagnose-usb.sh`
- Background: `launchctl print gui/$(id -u)/com.sarvstechnologies.androidconnect.usb-monitor` (if enabled). Check macOS Login Items & Extensions for permission, and report the status/error shown in app Settings. The monitor's errors are visible in Console via process `usb-monitor`.
- If the monitor misdetects a device, provide phone model and output from `ioreg -r -c IOUSBHostInterface -l`. Remove personal serial numbers before sharing logs.

## Installing on a second Mac (developer-build only)
The archive `dist/AndroidConnect-macOS.zip` contains the locally ad-hoc signed app, not Xcode source. On a compatible Apple Silicon Mac install Homebrew runtime dependencies (`brew install libmtp python`), extract the archive, copy the app to Applications, and open it. Xcode is not needed to run this already-built app. Gatekeeper may block this non-notarized developer build; do not disable macOS security globally. The library versions and minimum OS must match the built helper. Other architectures and earlier macOS versions are unverified.

A stable public release should bundle and license the runtime libraries, build for supported OS/architectures, use consistent Developer ID signing including the background helper and Sparkle, notarize/staple, then sign the final archive with Sparkle. Test installation and signed updating on a clean Mac first. The current local build script is not a production notarization pipeline.
