#!/bin/bash
# First-time local setup. The private key stays in the login Keychain.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 ]] || { echo 'Usage: scripts/setup-github-updates.sh OWNER/REPO /path/to/Sparkle/bin'; exit 2; }
TOOLS="$(cd "$2" && pwd)"
[[ -x "$TOOLS/generate_keys" && -x "$TOOLS/sign_update" ]] || { echo 'Download Sparkle release tools from its official GitHub releases.'; exit 1; }
"$TOOLS/generate_keys"
printf 'Paste the PUBLIC Ed25519 key printed above: '
IFS= read -r KEY
./scripts/configure-updates.sh "$1" "$KEY"
echo 'Rebuild and install this configured version before testing an update.'
