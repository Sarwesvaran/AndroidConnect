#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cc -std=gnu11 -Wall -Wextra -Werror -Itests/mock Helper/mtp.c -o "$TMP/mtp-helper"
python3 scripts/probe-session.py "$TMP/mtp-helper"
python3 tests/mock/test-progress.py "$TMP/mtp-helper"
swiftc -swift-version 5 Sources/TransferProgress.swift Sources/MTP.swift tests/mock/SessionTest.swift -o "$TMP/session-test"
"$TMP/session-test" "$TMP/mtp-helper"
