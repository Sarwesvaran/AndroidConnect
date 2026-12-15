# Android Connect changelog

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
