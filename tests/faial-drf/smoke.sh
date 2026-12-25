#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Non-decoy smoke test for ghcr.io/atome-project/faial-drf:2026.12.
# Simulates GitHub Actions overriding $HOME to an empty directory.
set -euo pipefail

export HOME=/tmp/gha-fake-home
rm -rf "${HOME}"
mkdir -p "${HOME}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Checking race-free kernel (must exit 0)"
faial-drf "${SCRIPT_DIR}/saxpy_drf.cu"

echo "==> Checking intentionally racy kernel (must exit non-zero)"
if faial-drf "${SCRIPT_DIR}/racy_race.cu"; then
  echo "error: faial-drf failed to detect an obvious data race in racy_race.cu" >&2
  exit 1
fi

echo "PASS: faial-drf smoke test succeeded (DRF accepted, race rejected)"
