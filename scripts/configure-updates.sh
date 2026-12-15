#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# != 2 || ! "$1" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  echo 'Usage: scripts/configure-updates.sh OWNER/REPO SPARKLE_PUBLIC_ED_KEY' >&2; exit 2
fi
python3 - "$1" "$2" <<'PY'
import base64, plistlib, sys
from pathlib import Path
repo,key=sys.argv[1:]
if len(base64.b64decode(key, validate=True)) != 32:
    raise SystemExit('Expected a 32-byte Sparkle Ed25519 public key in base64.')
p=Path('Config/Info.plist'); d=plistlib.loads(p.read_bytes())
d.update(SUFeedURL=f'https://github.com/{repo}/releases/latest/download/appcast.xml', SUPublicEDKey=key, SUVerifyUpdateBeforeExtraction=True, SUEnableAutomaticChecks=True)
p.write_bytes(plistlib.dumps(d, sort_keys=False))
print('Configured:', d['SUFeedURL'])
PY
