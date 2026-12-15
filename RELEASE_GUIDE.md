# First release: Android Connect 1.0.0 candidate

Keep V0.1.12 installed in /Applications for the real update test. It has a configured update key and the user reports auto-launch works. Do not generate another Sparkle key. The existing feed is https://github.com/Sarwesvaran/AndroidConnect/releases/latest/download/appcast.xml. A 404 is expected until a public Latest release with this asset exists. A Git tag is not a release.

## Merge into your existing Git checkout

Download the source ZIP to Downloads, quit Android Connect and stop all file transfers. Back up any uncommitted work first. In Terminal:

```sh
cd ~/Documents/mine-project/AndroidConnect/AndroidConnect
git status --short
# Preserve existing work before continuing if anything is listed.
TEMP_DIR=$(mktemp -d)
unzip ~/Downloads/AndroidConnect-v1.0.0-source.zip -d "$TEMP_DIR"
rsync -av --exclude='.git/' --exclude='.gitignore' --exclude='Config/Info.plist' --exclude='build/' --exclude='dist/' "$TEMP_DIR/AndroidConnect/" ./
chmod +x scripts/*.sh
/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' Config/Info.plist
/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' Config/Info.plist
```

Check that the key equals that of the installed V0.1.12; if it differs, stop and investigate rather than rotating keys. Build with `./scripts/build.sh`. Do not replace the installed V0.1.12 yet. Test the candidate manually if needed, then restore V0.1.12 in Applications before testing updates. The release script rebuilds from the committed source.

## Publish a validation release

Review `git status --short` and `git diff`. Commit only intended project changes; do not commit logs, private keys or credentials. Then:

```sh
git add -A
git commit -m "Android Connect 1.0.0 release candidate"
git push origin main
git tag v1.0.0
git push origin v1.0.0
./scripts/release-github.sh Sarwesvaran/AndroidConnect ../Sparkle-for-Swift-Package-Manager/bin --draft
```

Use a new tag only; if one already exists, inspect it instead of moving a published tag. The script checks local and remote tag commits, builds, signs the update ZIP using the existing Keychain key, validates the signature against the embedded public key, builds a developer-install DMG and creates a draft. It never publishes automatically. In GitHub Releases review the draft and all four assets (ZIP, DMG, appcast.xml, SHA256SUMS.txt). The ZIP and appcast must not be modified after signing. Label the release a validation build. Publish as Latest, without the prerelease checkbox, only if you intend to expose it publicly for testing. The current feed cannot see a draft or prerelease. If you prefer no public candidate, publish a separate lower-numbered validation release before 1.0.0 instead.

```sh
./scripts/verify-public-feed.sh Sarwesvaran/AndroidConnect
```

This downloads the anonymous public feed and archive and compares them with the staged files. If it fails, check that the intended release is Latest and assets exist. To check a missing draft: `gh release list --repo Sarwesvaran/AndroidConnect`. If release staging fails, send the terminal error; write logs outside the checkout.

## Acceptance gate

In installed V0.1.12 (same public key), finish transfers and stop sharing, enable automatic checks, choose Test update feed then Check for Updates. Verify 1.0.0 popup and release notes, download, signature acceptance, installation and relaunch, About version 1.0.0. Check again for no update. Re-test USB send/receive, copy/move/delete with disposable files, auto-launch and Direct Wi-Fi. Confirm disabling monitoring works. Test clean installation on another compatible Apple Silicon Mac with required runtime dependencies. Only then consider this build validated for those machines. If a published candidate needs fixes, publish a new version with an increased build number; do not silently replace an already-published signed archive.

For production stable distribution, see INSTALL_NEW_MAC.md. No public GitHub release, Mac build, notarization, or end-to-end install was performed by the source creator.
