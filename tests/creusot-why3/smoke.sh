#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# End-to-end smoke test for ghcr.io/atome-project/creusot-why3:0.16.
# Simulates GitHub Actions overriding $HOME to an empty directory.
set -euo pipefail

export HOME=/tmp/gha-fake-home
WORK_DIR=/tmp/creusot-smoke
rm -rf "${HOME}" "${WORK_DIR}"
mkdir -p "${HOME}" "${WORK_DIR}/src"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "==> Checking system dependencies needed by atome-core / atome-nuclear"
pkg-config --exists hdf5
clang++ --version | head -n 1

cat > "${WORK_DIR}/rust-toolchain.toml" <<'EOF'
[toolchain]
channel = "nightly-2026-10-26"
components = ["rustfmt", "clippy"]
EOF

cat > "${WORK_DIR}/Cargo.toml" <<'EOF'
[package]
name = "atome-creusot-smoke"
version = "0.1.0"
edition = "2024"

[dependencies]
creusot-std = "0.16"
EOF

cat > "${WORK_DIR}/why3find.json" <<'EOF'
{
  "fast": 0.2,
  "time": 5,
  "depth": 6,
  "packages": ["creusot"],
  "provers": ["alt-ergo", "z3", "cvc5"],
  "tactics": ["compute_specified", "split_vc"],
  "drivers": [],
  "warnoff": ["unused_variable", "axiom_abstract"]
}
EOF

cat > "${WORK_DIR}/src/lib.rs" <<'EOF'
use creusot_std::logic::real::Real;
use creusot_std::prelude::*;

#[requires(a@ + b@ <= u32::MAX@)]
#[ensures(result@ == a@ + b@)]
pub fn smoke_checked_add(a: u32, b: u32) -> u32 {
    a + b
}

#[logic]
#[requires(x > Real::zero())]
#[requires(y > Real::zero())]
#[ensures(x + y > Real::zero())]
pub fn smoke_positive_real_sum(x: Real, y: Real) {}
EOF

echo "==> Verifying Creusot toolchain versions"
VER_OUT="$(env -C "${WORK_DIR}" cargo creusot version)"
printf '%s\n' "${VER_OUT}"
for tok in "cargo-creusot 0.16.0" "nightly-2026-10-26" "Why3" "why3find" "alt-ergo" "z3" "cvc5"; do
  if ! printf '%s\n' "${VER_OUT}" | grep -q "${tok}"; then
    echo "error: expected '${tok}' in 'cargo creusot version' output" >&2
    exit 1
  fi
done

echo "==> Proving smoke crate VCs with SMT solvers"
env -C "${WORK_DIR}" cargo creusot

echo "==> Replaying saved proofs (--replay)"
env -C "${WORK_DIR}" cargo creusot --replay

echo "PASS: creusot-why3 smoke test succeeded"
