# Current release: 1.0.0 candidate

Follow [RELEASE_GUIDE.md](RELEASE_GUIDE.md). Historical V0.1.10 instructions below are retained for reference, not for the current tag.

# GitHub Releases and automatic updates — V0.1.10

This is a local Apple Silicon developer release. Keep the working Homebrew libmtp/libusb and Python 3 on the Mac; the current app does not bundle these libraries or Python. Public redistribution requires a portable build, Developer ID signing and notarization, which are not implemented by this release script. The feed is dedicated to Android Connect arm64 builds only. Never publish Intel or unrelated releases as Latest in this repository.

## One-time setup

1. Install the GitHub CLI: `brew install gh`. Run `gh auth login` and choose GitHub.com.
2. Create a **public** GitHub repository dedicated to Android Connect (e.g. `Sarwesvaran/AndroidConnect`). The preconfigured repository name is AndroidConnect. If you choose another repository, configure its feed explicitly. For a new repository, initialize Git from the extracted project (`git init -b main`); do not initialize or replace an existing repository unnecessarily.
3. Download the official Sparkle distribution from https://github.com/sparkle-project/Sparkle/releases and extract it. Locate its `bin` directory containing `generate_keys` and `sign_update` (not the `.xcframework`).
4. In the project folder run `./scripts/setup-github-updates.sh Sarwesvaran/AndroidConnect /path/to/Sparkle/bin`. Paste **only the public key** printed by `generate_keys` when prompted. Keep the private key in your Mac's Keychain and back it up securely; do not commit or upload it. The public key and feed URL in Config/Info.plist can be committed. Reuse the same key for future versions.
5. Run `./scripts/build.sh`, then copy `dist/Android Connect.app` to `/Applications` and launch it. Settings shows the configured GitHub feed. If V0.1.9 already has the same feed and signing key, it may receive this release after publication. Otherwise install the configured V0.1.10 manually once.

## Stage V0.1.10

From the project folder:

```sh
./scripts/release-github.sh Sarwesvaran/AndroidConnect /path/to/Sparkle/bin
```

This creates `dist/release/v0.1.10/AndroidConnect-0.1.10-arm64.zip`, `appcast.xml`, and `SHA256SUMS.txt`. The signature is verified against the public key embedded in the exact ZIP. It does not upload anything by default. Do not modify or recompress the archive after signing.

Commit the source (including configured public key/feed and release notes) and push it to your repository. For a NEW repository only, after `git init -b main`:

```sh
git add .
git commit -m "Android Connect v0.1.10"
gh repo create Sarwesvaran/AndroidConnect --public --source=. --remote=origin --push
```

For an existing repository, use its existing remote and normal commit/push workflow instead. Tag the source commit and push the tag:

```sh
git tag v0.1.10
git push origin v0.1.10
./scripts/release-github.sh Sarwesvaran/AndroidConnect /path/to/Sparkle/bin --draft
```

The `--draft` option requires a clean checkout and a matching existing remote tag, then uploads the three assets to a draft release. Review the draft and publish it as Latest on GitHub after testing. Alternatively create a release manually from the staged assets. Do not publish a release without its appcast. GitHub's `releases/latest/download/appcast.xml` requires a published, non-prerelease Latest release. Do not overwrite or reuse a released tag.

## Future version / end-to-end test

Keep V0.1.10 installed. Change `MARKETING_VERSION` to `0.1.11` and `CURRENT_PROJECT_VERSION` to `12` in project.yml; update RELEASE_NOTES.md. Commit, push and tag the new source. Stage it and create the next draft using the same command; review and publish as Latest. `CFBundleVersion` MUST increase every release. In the installed V0.1.10, end all transfers and choose Settings > Check for Updates, or reopen the app with automatic checks enabled. Verify Sparkle displays the new version, downloads the signed ZIP, installs and relaunches V0.1.11. Sparkle manages temporary update data; do not delete its working directories while an update is running. Verify the version in About and retest USB/Direct Wi-Fi. Check GitHub's release URL if no updates are offered.

## Boundaries

The update pipeline uses Sparkle's archive Ed25519 signing and HTTPS; the appcast itself is not separately signed. No private keys or GitHub credentials are included. Local ad-hoc signing is for developer testing; actual Sparkle installation on macOS is unverified here. If an update fails, capture the Sparkle error. For production distribution, use Developer ID, notarization, portable dependencies, and test the full update chain. Never weaken signing checks to make an update install.

## Update window and installation

The standard Sparkle update window shows the version and formatted release notes, with installation instructions. Automatic checks are enabled by default (on launch and hourly while the app is open, subject to Sparkle scheduling and saved user preferences). No silent automatic installation is offered. Select Install Update, wait for download and signature verification, and follow the relaunch prompts. Use Settings to switch off automatic checks or to check manually. The current version's release notes are also bundled into Settings. Sparkle controls its temporary files and cleanup. A skipped update may not show again on background checks; use Check for Updates manually.

If you have previously configured V0.1.9, preserve the original public key and private Keychain key. Do not create a new key for each release. To copy the public key from an installed, configured app:

```sh
KEY=$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' '/Applications/Android Connect.app/Contents/Info.plist')
./scripts/configure-updates.sh Sarwesvaran/AndroidConnect "$KEY"
```

This only copies the public key. You still need the original signing key in Keychain to publish. If no key was previously configured, use setup-github-updates.sh as documented above. The source archive deliberately has an empty key, so it cannot enable updates before configuration.
