#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# End-to-end smoke test for ghcr.io/atome-project/rocq:9.3.1.
# Simulates GitHub Actions overriding $HOME to an empty directory.
set -euo pipefail

export HOME=/tmp/gha-fake-home
WORK_DIR=/tmp/rocq-smoke
LOCK_FILE=/opt/atome-rocq.opam.switch
ROCQ_SWITCH="${ROCQ_SWITCH:-atome-rocq}"
rm -rf "${HOME}" "${WORK_DIR}"
mkdir -p "${HOME}" "${WORK_DIR}/theories"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "==> Verifying installed opam packages match ${LOCK_FILE}"
INSTALLED_OUT="$(opam list --switch="${ROCQ_SWITCH}" --color=never --installed --short --columns=name,version)"
python3 - "${LOCK_FILE}" "${INSTALLED_OUT}" <<'PY'
import pathlib
import re
import sys

lock_text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
installed_lines = sys.argv[2].splitlines()

tracked = [
    "rocq-core",
    "rocq-runtime",
    "rocq-prover",
    "rocq-stdlib",
    "coq-flocq",
    "coq-interval",
    "coq-coquelicot",
    "rocq-mathcomp-ssreflect",
    "rocq-bignums",
    "dune",
]

m_inst = re.search(r"installed:\s*\[(.*?)\]", lock_text, flags=re.DOTALL)
if not m_inst:
    print("error: missing 'installed:' section in opam switch lock", file=sys.stderr)
    sys.exit(1)

locked = {}
for tok in re.findall(r'"([^"]+)"', m_inst.group(1)):
    if "." in tok:
        name, ver = tok.split(".", 1)
        if name in tracked:
            locked[name] = ver

installed = {}
for line in installed_lines:
    line = re.sub(r"\x1b\[[0-9;]*m", "", line)
    parts = line.split()
    if len(parts) >= 2 and parts[0] in tracked:
        installed[parts[0]] = parts[1]

errors = []
for pkg in tracked:
    want = locked.get(pkg)
    got = installed.get(pkg)
    if want is None:
        errors.append(f"{pkg}: missing from switch lock")
    elif got != want:
        errors.append(f"{pkg}: lock={want}, installed={got!r}")
    else:
        print(f"PASS  {pkg:<26} {got}")

if errors:
    for err in errors:
        print(f"FAIL  {err}", file=sys.stderr)
    sys.exit(1)
PY

echo "==> Building Dune Rocq smoke theory (Stdlib.Unicode.Utf8 + Flocq + Interval)"
cat > "${WORK_DIR}/dune-project" <<'EOF'
(lang dune 3.21)
(using rocq 0.11)
EOF

cat > "${WORK_DIR}/theories/dune" <<'EOF'
(rocq.theory
 (name AtomeSmoke)
 (theories Stdlib Flocq Coquelicot Interval Bignums mathcomp HB elpi elpi_elpi Ltac2))
EOF

cat > "${WORK_DIR}/theories/Smoke.v" <<'EOF'
(* SPDX-License-Identifier: MIT *)
From Stdlib Require Import Unicode.Utf8 Reals Lra.
From Flocq Require Import Core.Defs Core.Zaux Core.Raux.
From Interval Require Import Tactic.

Local Open Scope R_scope.

Lemma smoke_interval_and_flocq : ∀ x : R, 0 <= x <= 1 -> exp x <= 3.
Proof.
  intros x Hx.
  interval.
Qed.

Lemma smoke_raux_bpow_pos : ∀ e : Z, 0 < bpow radix2 e.
Proof.
  intro e.
  apply bpow_gt_0.
Qed.
EOF

env -C "${WORK_DIR}" dune build

echo "PASS: rocq smoke test succeeded"
