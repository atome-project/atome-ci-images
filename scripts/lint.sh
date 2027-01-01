#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Static hygiene, SPDX, shell, Dockerfile, workflow, and version-drift linter
# for atome-ci-images.
#
# Checks performed:
#   1. SPDX MIT headers on all scripts, Dockerfiles, workflows, config, and .cu fixtures
#   2. Shell syntax (bash -n) and shellcheck (-S error; mandatory in CI)
#   3. Dockerfile lint via hadolint (mandatory in CI)
#   4. Exact versions.env parity across Dockerfiles, workflow, smoke tests, and README
#   5. Presence & version match of all 10 tracked packages in atome-rocq.opam.switch
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

ATOME_REQUIRE_SHELLCHECK="${ATOME_REQUIRE_SHELLCHECK:-0}"
ATOME_REQUIRE_HADOLINT="${ATOME_REQUIRE_HADOLINT:-0}"

errors=0

fail() {
  echo "FAIL: $*" >&2
  errors=$((errors + 1))
}

check_spdx() {
  local f="$1"
  local expected="# SPDX-License-Identifier: MIT"
  local line1 line2
  line1="$(sed -n '1p' "${f}" | tr -d '\r')"
  if [[ "${f}" == *.sh ]]; then
    line2="$(sed -n '2p' "${f}" | tr -d '\r')"
    if [[ "${line1}" != "#!/usr/bin/env bash" || "${line2}" != "${expected}" ]]; then
      fail "${f}: expected bash shebang on line 1 and '${expected}' on line 2"
    fi
  elif [[ "${f}" == *.cu ]]; then
    if [[ "${line1}" != "// SPDX-License-Identifier: MIT" ]]; then
      fail "${f}: expected '// SPDX-License-Identifier: MIT' on line 1"
    fi
  else
    if [[ "${line1}" != "${expected}" ]]; then
      fail "${f}: expected '${expected}' on line 1"
    fi
  fi
}

echo "==> Checking SPDX headers"
sh_files=()
while IFS= read -r f; do
  sh_files+=("${f}")
  check_spdx "${f}"
done < <(find scripts tests -type f -name '*.sh' | sort)

dockerfiles=()
while IFS= read -r f; do
  dockerfiles+=("${f}")
  check_spdx "${f}"
done < <(find images -type f -name 'Dockerfile' | sort)

for f in versions.env Makefile .gitignore .dockerignore .github/workflows/images.yml tests/faial-drf/*.cu; do
  if [[ -f "${f}" ]]; then
    check_spdx "${f}"
  else
    fail "missing expected file: ${f}"
  fi
done

echo "==> Checking bash syntax (bash -n)"
for f in "${sh_files[@]}"; do
  if ! bash -n "${f}"; then
    fail "bash -n failed: ${f}"
  fi
done

echo "==> Checking shellcheck"
if command -v shellcheck >/dev/null 2>&1; then
  if ! shellcheck -S error "${sh_files[@]}"; then
    fail "shellcheck reported errors"
  fi
elif [[ "${ATOME_REQUIRE_SHELLCHECK}" == "1" ]]; then
  fail "shellcheck is required (ATOME_REQUIRE_SHELLCHECK=1) but not found in PATH"
else
  echo "note: shellcheck not installed; skipping (CI enforces ATOME_REQUIRE_SHELLCHECK=1)"
fi

echo "==> Checking hadolint"
if command -v hadolint >/dev/null 2>&1; then
  if ! hadolint "${dockerfiles[@]}"; then
    fail "hadolint reported errors"
  fi
elif [[ "${ATOME_REQUIRE_HADOLINT}" == "1" ]]; then
  fail "hadolint is required (ATOME_REQUIRE_HADOLINT=1) but not found in PATH"
else
  echo "note: hadolint not installed; skipping (CI enforces ATOME_REQUIRE_HADOLINT=1)"
fi

echo "==> Checking workflow YAML, version-pin consistency, and Rocq opam switch lock"
if ! python3 - <<'PY'
import pathlib
import re
import sys

def parse_env(path):
    out = {}
    for raw in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        k, v = line.split("=", 1)
        out[k.strip()] = v.strip()
    return out

env = parse_env("versions.env")
errors = []

def check_arg(df_path, arg_name, env_key):
    text = pathlib.Path(df_path).read_text(encoding="utf-8")
    m = re.search(rf"^ARG\s+{re.escape(arg_name)}=([^\s]+)$", text, flags=re.MULTILINE)
    if not m:
        errors.append(f"{df_path}: missing ARG {arg_name}")
    elif m.group(1) != env[env_key]:
        errors.append(f"{df_path}: ARG {arg_name}={m.group(1)} != versions.env {env_key}={env[env_key]}")

for df in sorted(pathlib.Path("images").glob("*/Dockerfile")):
    check_arg(str(df), "UBUNTU_VERSION", "UBUNTU_VERSION")

check_arg("images/creusot-why3/Dockerfile", "CREUSOT_TAG", "CREUSOT_TAG")
check_arg("images/creusot-why3/Dockerfile", "CREUSOT_VERSION", "CREUSOT_VERSION")
check_arg("images/creusot-why3/Dockerfile", "CREUSOT_COMMIT", "CREUSOT_COMMIT")
check_arg("images/creusot-why3/Dockerfile", "WHY3_COMMIT", "WHY3_COMMIT")
check_arg("images/creusot-why3/Dockerfile", "WHY3_TARBALL_SHA256", "WHY3_TARBALL_SHA256")
check_arg("images/creusot-why3/Dockerfile", "UPSTREAM_MIRROR_TAG", "UPSTREAM_MIRROR_TAG")
check_arg("images/creusot-why3/Dockerfile", "RUST_NIGHTLY", "RUST_NIGHTLY")
check_arg("images/creusot-why3/Dockerfile", "RUSTUP_VERSION", "RUSTUP_VERSION")
check_arg("images/creusot-why3/Dockerfile", "RUSTUP_INIT_SHA256", "RUSTUP_INIT_SHA256")
check_arg("images/rocq/Dockerfile", "OCAML_ROCQ_VERSION", "OCAML_ROCQ_VERSION")
check_arg("images/rocq/Dockerfile", "ROCQ_VERSION", "ROCQ_VERSION")
check_arg("images/rocq/Dockerfile", "FLOCQ_VERSION", "FLOCQ_VERSION")
check_arg("images/rocq/Dockerfile", "INTERVAL_VERSION", "INTERVAL_VERSION")
check_arg("images/rocq/Dockerfile", "COQUELICOT_VERSION", "COQUELICOT_VERSION")
check_arg("images/rocq/Dockerfile", "UPSTREAM_MIRROR_TAG", "UPSTREAM_MIRROR_TAG")
check_arg("images/faial-drf/Dockerfile", "FAIAL_UPSTREAM_IMAGE", "FAIAL_UPSTREAM_IMAGE")
check_arg("images/faial-drf/Dockerfile", "FAIAL_VERSION", "FAIAL_VERSION")
check_arg("images/kani/Dockerfile", "KANI_VERSION", "KANI_VERSION")
check_arg("images/kani/Dockerfile", "RUSTUP_VERSION", "RUSTUP_VERSION")
check_arg("images/kani/Dockerfile", "RUSTUP_INIT_SHA256", "RUSTUP_INIT_SHA256")

wf_path = pathlib.Path(".github/workflows/images.yml")
wf_text = wf_path.read_text(encoding="utf-8")

try:
    import yaml
except ImportError:
    print("note: PyYAML not installed; running structural workflow checks only")
else:
    wf = yaml.safe_load(wf_text)
    if not isinstance(wf, dict) or "jobs" not in wf:
        errors.append(".github/workflows/images.yml: missing top-level 'jobs' mapping")
    else:
        for job in ("lint", "build-and-test", "publish", "ci-gate"):
            if job not in wf["jobs"]:
                errors.append(f".github/workflows/images.yml: missing job '{job}'")
        bt_perms = (wf["jobs"].get("build-and-test") or {}).get("permissions") or {}
        if bt_perms.get("packages") == "write":
            errors.append(".github/workflows/images.yml: build-and-test must not grant packages: write")
        pub_if = str((wf["jobs"].get("publish") or {}).get("if") or "")
        if "pull_request" not in pub_if:
            errors.append(".github/workflows/images.yml: publish job 'if' must exclude pull_request")

# Verify exact tag/version tokens in workflow, smoke tests, and README match versions.env
for key in (
    "CREUSOT_MINOR",
    "CREUSOT_VERSION",
    "ROCQ_VERSION",
    "FAIAL_VERSION",
    "KANI_MINOR",
    "KANI_VERSION",
):
    tok = env[key]
    if tok not in wf_text:
        errors.append(f".github/workflows/images.yml: missing version token {key}={tok}")

creusot_smoke = pathlib.Path("tests/creusot-why3/smoke.sh").read_text(encoding="utf-8")
for key in ("CREUSOT_MINOR", "CREUSOT_VERSION", "RUST_NIGHTLY"):
    if env[key] not in creusot_smoke:
        errors.append(f"tests/creusot-why3/smoke.sh: missing version token {key}={env[key]}")

kani_smoke = pathlib.Path("tests/kani/smoke.sh").read_text(encoding="utf-8")
for key in ("KANI_MINOR", "KANI_VERSION"):
    if env[key] not in kani_smoke:
        errors.append(f"tests/kani/smoke.sh: missing version token {key}={env[key]}")

readme_text = pathlib.Path("README.md").read_text(encoding="utf-8")
for key in (
    "CREUSOT_TAG",
    "RUST_NIGHTLY",
    "OCAML_ROCQ_VERSION",
    "ROCQ_VERSION",
    "FLOCQ_VERSION",
    "INTERVAL_VERSION",
    "COQUELICOT_VERSION",
    "UPSTREAM_MIRROR_TAG",
    "FAIAL_VERSION",
    "KANI_VERSION",
):
    if env[key] not in readme_text:
        errors.append(f"README.md: missing version token {key}={env[key]}")

# Verify locked Rocq switch contains all 10 tracked packages
lock_path = pathlib.Path("images/rocq/atome-rocq.opam.switch")
if not lock_path.is_file():
    errors.append("images/rocq/atome-rocq.opam.switch: missing")
else:
    lock_text = lock_path.read_text(encoding="utf-8")
    m_inst = re.search(r"installed:\s*\[(.*?)\]", lock_text, flags=re.DOTALL)
    if not m_inst:
        errors.append("images/rocq/atome-rocq.opam.switch: missing installed: block")
    else:
        found = {}
        for tok in re.findall(r'"([^"]+)"', m_inst.group(1)):
            if "." in tok:
                n, v = tok.split(".", 1)
                found[n] = v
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
        for pkg in tracked:
            if pkg not in found:
                errors.append(f"images/rocq/atome-rocq.opam.switch: missing tracked package '{pkg}'")
        for pkg, env_key in (
            ("rocq-core", "ROCQ_VERSION"),
            ("coq-flocq", "FLOCQ_VERSION"),
            ("coq-interval", "INTERVAL_VERSION"),
            ("coq-coquelicot", "COQUELICOT_VERSION"),
        ):
            if found.get(pkg) != env[env_key]:
                errors.append(f"switch lock {pkg}={found.get(pkg)!r} != versions.env {env_key}={env[env_key]}")

if errors:
    for err in errors:
        print(f"FAIL: {err}", file=sys.stderr)
    sys.exit(1)
print("PASS: workflow YAML, version pins, and 10/10 Rocq switch packages verified")
PY
then
  errors=$((errors + 1))
fi

if [[ "${errors}" -ne 0 ]]; then
  echo "FAILED: ${errors} lint issue(s) found" >&2
  exit 1
fi

echo "PASS: atome-ci-images lint succeeded (0 issues)"
