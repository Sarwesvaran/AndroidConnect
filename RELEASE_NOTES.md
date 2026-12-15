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
