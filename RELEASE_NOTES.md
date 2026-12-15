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
