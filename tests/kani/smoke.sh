#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# End-to-end smoke test for ghcr.io/atome-project/kani:0.68.
# Simulates GitHub Actions overriding $HOME to an empty directory.
set -euo pipefail

export HOME=/tmp/gha-fake-home
WORK_DIR=/tmp/kani-smoke
rm -rf "${HOME}" "${WORK_DIR}"
mkdir -p "${HOME}" "${WORK_DIR}/src"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "==> Checking Kani version and system dependencies"
KANI_VER="$(cargo kani --version)"
echo "${KANI_VER}"
if ! printf '%s\n' "${KANI_VER}" | grep -q "0.68.0"; then
  echo "error: expected Kani 0.68.0, got '${KANI_VER}'" >&2
  exit 1
fi
pkg-config --exists hdf5
clang++ --version | head -n 1

cat > "${WORK_DIR}/Cargo.toml" <<'EOF'
[package]
name = "atome-kani-smoke"
version = "0.1.0"
edition = "2024"
EOF

cat > "${WORK_DIR}/src/lib.rs" <<'EOF'
#[cfg(kani)]
#[kani::proof]
fn check_bounded_u32_add() {
    let a: u32 = kani::any();
    let b: u32 = kani::any();
    kani::assume(a <= 1000 && b <= 1000);
    assert!(a + b <= 2000);
}
EOF

echo "==> Running Kani bounded model checking harness"
OUT="$(env -C "${WORK_DIR}" cargo +stable kani --output-format terse)"
printf '%s\n' "${OUT}"
if ! printf '%s\n' "${OUT}" | grep -q "VERIFICATION:- SUCCESSFUL"; then
  echo "error: Kani smoke harness did not report VERIFICATION:- SUCCESSFUL" >&2
  exit 1
fi

echo "PASS: kani smoke test succeeded"
