# `atome-ci-images`

[![Build & Publish CI Images](https://github.com/atome-project/atome-ci-images/actions/workflows/images.yml/badge.svg?branch=main)](https://github.com/atome-project/atome-ci-images/actions/workflows/images.yml)

Shared, version-pinned `linux/amd64` container images for formal verification CI across the `atome-project` repositories, published to `ghcr.io/atome-project/*`.

Every base OS tag, toolchain version, upstream commit SHA, and image digest is declared once in [`versions.env`](versions.env) and verified against all Dockerfiles, smoke tests, this `README.md`, and [`.github/workflows/images.yml`](.github/workflows/images.yml) by `make lint` ([`scripts/lint.sh`](scripts/lint.sh)).

---

## Image Matrix (`linux/amd64`, Ubuntu `24.04`)

| Consumer Tag | All Published Tags | Base & Provenance | Exact Pinned Toolchains | Primary Consumers |
| :--- | :--- | :--- | :--- | :--- |
| **`ghcr.io/atome-project/creusot-why3:0.16`** | `0.16`, `0.16.0`, `latest`, `sha-*` | `ubuntu:24.04` (glibc `2.39`) | Creusot `v0.16.0` (commit `bd2a1c60706e73bbf0ab720f2399467d5d22ec8c`), Rust `nightly-2026-10-26` + `stable`, Why3 `1.8.2+git`, `why3find`, Alt-Ergo `2.6.4`, Z3 `5.3.2`, CVC4 `1.8`, CVC5 `1.4.1`, Colibri2 `0.7.1`, HDF5, `clang++` | `atome-core`, `atome-nuclear`, `atome-proof-layering`, `atome-mc` (**Gate 6**) |
| **`ghcr.io/atome-project/rocq:9.3.1`** | `9.3.1`, `latest`, `sha-*` | `ubuntu:24.04` | OCaml `5.3.0` (`atome-rocq` opam switch), Rocq `9.3.1`, `rocq-stdlib 9.2.0`, Flocq `4.2.2`, Interval `4.11.5`, Coquelicot `3.4.5`, MathComp-ssreflect `2.6.0`, Bignums `9.0.0+rocq9.2`, Dune `3.25.0` (locked in [`images/rocq/atome-rocq.opam.switch`](images/rocq/atome-rocq.opam.switch)) | `atome-core`, `atome-nuclear`, `atome-proof-layering`, `atome-mc` |
| **`ghcr.io/atome-project/faial-drf:2026.12`** | `2026.12`, `latest`, `sha-*` | `ubuntu:24.04` + digest-pinned `registry.gitlab.com/umb-svl/faial/faial-tools@sha256:e9253e9e...` (commit `c42ec65386801b19642cb32e8c8bda9c2268e2ba`) | `faial-drf` (`umb-svl/faial` multi-stage copy to `/opt/faial`), `clang`, `make`, `python3`, `shellcheck` | `atome-nuclear`, `atome-mc` (**Faial DRF**) |
| **`ghcr.io/atome-project/kani:0.68`** | `0.68`, `0.68.0`, `latest`, `sha-*` | `ubuntu:24.04` | Rust `stable` (`rustfmt`, `clippy`), Kani `0.68.0` + CBMC (`KANI_HOME=/opt/kani`), HDF5, `clang++` | `atome-core`, `atome-nuclear`, `atome-proof-layering`, `atome-mc` |

### Container Runtime Invariants (`$HOME`-Override Safe)

GitHub Actions container jobs override `$HOME` to `/github/home`, which silently breaks toolchains installed under `/root`. Every image enforces:

- **Fixed `/opt/*` prefixes:** `RUSTUP_HOME=/opt/rustup`, `CARGO_HOME=/opt/cargo`, `OPAMROOT=/opt/opam`, `CREUSOT_DATA_HOME=/opt/creusot/share/creusot` (`XDG_*` under `/opt/creusot/*`), `KANI_HOME=/opt/kani`, and `/opt/faial`.
- **World-readable permissions & `/usr/local/bin` symlinks:** Tool trees are `chmod -R a+rX`, Creusot config is read-only (`a+rX`), cache dir is sticky-writable (`1777`), and entrypoints (`cargo-creusot`, `cargo-kani`, `kani`) are symlinked into `/usr/local/bin`.
- **Simulated GHA verification:** Every smoke test runs with `-e HOME=/tmp/gha-fake-home` pointing to a fresh empty directory to prove zero dependency on `/root`.

---

## Local Build & Verification

Requires Docker (or Podman via `CONTAINER_CLI=podman`). On Apple Silicon hosts, `Makefile` explicitly sets `--platform linux/amd64` so local builds match GitHub Actions runners.

```bash
# 1. Static lint: SPDX headers, bash -n, shellcheck, hadolint, YAML, versions.env drift,
#    and all 10 tracked packages in images/rocq/atome-rocq.opam.switch
make lint

# 2. Build one image or all four locally (tagged atome-ci-test/<name>:<tag>)
make build-creusot
make build-rocq
make build-faial
make build-kani
make build-all

# 3. Run non-decoy smoke tests inside the built containers with simulated GHA $HOME
make test-creusot
make test-rocq
make test-faial
make test-kani
make test-all
```

### What Each Non-Decoy Smoke Test Proves

| Target | Test Script | Verification Executed Inside Container (`HOME=/tmp/gha-fake-home`) |
| :--- | :--- | :--- |
| `make test-creusot` | [`tests/creusot-why3/smoke.sh`](tests/creusot-why3/smoke.sh) | Verifies HDF5 + `clang++`, checks `cargo creusot version` tokens (`0.16.0`, `nightly-2026-10-26`, Why3, `why3find`, `alt-ergo`, `z3`, `cvc5`), proves real integer + `Real` VCs (`cargo creusot`), and replays saved proofs (`cargo creusot --replay`) |
| `make test-rocq` | [`tests/rocq/smoke.sh`](tests/rocq/smoke.sh) | Verifies all `10/10` installed opam packages against `/opt/atome-rocq.opam.switch`, then builds a Dune Rocq theory exercising `Stdlib.Unicode.Utf8`, `Flocq`, and `Interval` (`interval` tactic) |
| `make test-faial` | [`tests/faial-drf/smoke.sh`](tests/faial-drf/smoke.sh) | Asserts `faial-drf` accepts a race-free kernel ([`saxpy_drf.cu`](tests/faial-drf/saxpy_drf.cu), exit `0`) **and** rejects an intentionally racy kernel ([`racy_race.cu`](tests/faial-drf/racy_race.cu), non-zero exit) |
| `make test-kani` | [`tests/kani/smoke.sh`](tests/kani/smoke.sh) | Checks `cargo kani --version` (`0.68.0`), HDF5, and `clang++`, then runs a symbolic `u32` harness and requires `VERIFICATION:- SUCCESSFUL` |

---

## GHCR Publishing & Release Operations

Publishing is automated by [`.github/workflows/images.yml`](.github/workflows/images.yml) using GitHub Actions Buildx and least-privilege jobs (read-only PR builds separated from GHCR publishing):

1. **`lint` job (always runs first):** Installs `shellcheck` and SHA-256-verified `hadolint v2.14.0`, then runs `make lint` with `ATOME_REQUIRE_SHELLCHECK=1` and `ATOME_REQUIRE_HADOLINT=1`.
2. **`build-and-test` matrix (`permissions: { contents: read }`, `fail-fast: false`):**
   - Frees unused runner SDKs (`/usr/share/dotnet`, `/opt/ghc`, Android, Swift) before heavy formal-proof builds (`creusot-why3`, `rocq`).
   - Loads [`versions.env`](versions.env) into `GITHUB_ENV` and builds `linux/amd64` with scoped Buildx GitHub Actions cache (`type=gha,scope=<image>`; read-only cache on PRs).
   - **Test-before-push gate:** Loads the local image (`atome-ci-test/<name>:local`) and runs its non-decoy smoke test (`HOME=/tmp/gha-fake-home`) **before** any push occurs.
3. **`publish` matrix (`if: github.event_name != 'pull_request'`, `permissions: { contents: read, packages: write }`):**
   - **Pull requests:** Skipped entirely (never receives `packages: write`).
   - **Push to `main`**, **monthly scheduled rebuild** (`cron: "0 14 1 * *"`), or **manual `workflow_dispatch`** (selecting `all` or one specific image): Pushes the verified image to `ghcr.io/atome-project/<name>` with OCI metadata labels and version/commit tags (`<minor>`, `<full>`, `latest`, `sha-<commit>`).
4. **`ci-gate` job:** Single required branch-protection aggregator requiring `lint` and `build-and-test` to succeed, and `publish` to be `skipped` on PRs or `success` on non-PR events.

> **Upstream mirror (`upstream-mirror-2026.12`):** Inria's GitLab and GitLab Pages (`gitlab.inria.fr`, `*.gitlabpages.inria.fr`) occasionally return HTTP `502`/`504` or `"Serveur occupé"` HTML pages to CI runners. The `creusot-why3` and `rocq` Dockerfiles try the checksum-verified GitHub Release mirror `https://github.com/atome-project/atome-ci-images/releases/download/upstream-mirror-2026.12/` first (`why3`, `flocq`, `interval`, `coquelicot`) and fall back to upstream Inria if the mirror is unreachable. Every mirrored tarball is verified against its pinned SHA-256 (`WHY3_TARBALL_SHA256`) or opam SHA-512 checksum before use.

> **First publish only:** After the initial push to `main` publishes the four packages to GHCR, set package visibility to **Public** under **GitHub Org → Packages → Package settings → Change visibility** so consumer workflows can pull images without extra PAT credentials.

---

## Consumer Tag Pinning & Syncing the Locked Rocq Switch

### Pinning Tags in Consumer Workflows

- **Standard CI gates:** Pin the explicit version tag (`creusot-why3:0.16`, `rocq:9.3.1`, `faial-drf:2026.12`, `kani:0.68`) rather than floating `:latest` so toolchain upgrades are intentional PRs.
- **Strict release/audit reproducibility:** Pin an immutable commit tag (`sha-<short-sha>`) or full OCI digest (`@sha256:...`) from the GHCR package page.

### Updating Toolchain Pins or Syncing `atome-rocq.opam.switch` (`rocq.opam.locked`)

The Rocq container builds directly from the locked opam switch export at [`images/rocq/atome-rocq.opam.switch`](images/rocq/atome-rocq.opam.switch) (serving the same lock role as a `rocq.opam.locked` file) and installs all `10` tracked packages at exact versions:

`rocq-core` (`9.3.1`), `rocq-runtime` (`9.3.1`), `rocq-prover` (`meta.1`), `rocq-stdlib` (`9.2.0`), `coq-flocq` (`4.2.2`), `coq-interval` (`4.11.5`), `coq-coquelicot` (`3.4.5`), `rocq-mathcomp-ssreflect` (`2.6.0`), `rocq-bignums` (`9.0.0+rocq9.2`), and `dune` (`3.25.0`).

To sync the switch lock after updating a consumer repository's `rocq/atome-rocq.opam.switch`:

```bash
# From a sibling atome-core checkout:
make sync-rocq-switch
# Or from any consumer repo (e.g., atome-proof-layering):
cp ../atome-proof-layering/rocq/atome-rocq.opam.switch images/rocq/atome-rocq.opam.switch

# If ROCQ_VERSION, FLOCQ_VERSION, or INTERVAL_VERSION changed, update versions.env,
# images/rocq/Dockerfile ARG defaults, .github/workflows/images.yml tags, and this README,
# then verify zero drift across all 10 tracked packages:
make lint
```

After merging the updated image, verify consumer lockstep with `make check-rocq-switch` inside each consumer repo.

---

## GitHub Actions Usage Snippets

### Creusot 0.16 / Why3 Replay (`creusot-why3:0.16`)

```yaml
creusot-replay:
  name: Creusot 0.16 / Why3 Replay (Gate 6)
  runs-on: ubuntu-latest
  container:
    image: ghcr.io/atome-project/creusot-why3:0.16
  steps:
    - uses: actions/checkout@v6
    - run: make creusot
    - run: make layer2
```

### Multi-Repo Creusot Replay & Faial DRF (`atome-nuclear`)

```yaml
creusot-replay:
  name: Creusot 0.16 / Why3 Replay (Gate 6)
  runs-on: ubuntu-latest
  container:
    image: ghcr.io/atome-project/creusot-why3:0.16
  steps:
    - uses: actions/checkout@v6
      with:
        path: atome-nuclear
    - uses: actions/checkout@v6
      with:
        repository: atome-project/atome-core
        path: atome-core
    - working-directory: atome-nuclear
      run: make creusot && make layer2

faial-drf:
  name: Faial Static DRF Verification
  runs-on: ubuntu-latest
  container:
    image: ghcr.io/atome-project/faial-drf:2026.12
  steps:
    - uses: actions/checkout@v6
    - run: |
        for f in crates/atome-cuda/kernels/*.cu; do
          faial-drf "$f"
        done
```

### Rocq 9.3.1 / Flocq / Interval Replay (`rocq:9.3.1`)

```yaml
rocq-replay:
  name: Rocq 9.3.1 / Flocq / Interval Replay
  runs-on: ubuntu-latest
  container:
    image: ghcr.io/atome-project/rocq:9.3.1
  steps:
    - uses: actions/checkout@v6
    - run: make check-rocq-switch
    - run: make rocq
    - run: make check-axioms-strict
    - run: make check-assumptions
```

### Kani 0.68.0 Bounded Model Checking (`kani:0.68`)

```yaml
kani-verify:
  name: Kani 0.68.0 Bounded Model Checking
  runs-on: ubuntu-latest
  container:
    image: ghcr.io/atome-project/kani:0.68
  steps:
    - uses: actions/checkout@v6
    - run: make kani
```

---

## Repository Layout

```text
.
├── .github/workflows/images.yml          # Lint, build, smoke-test, GHCR publish & ci-gate
├── LICENSE                               # MIT License
├── Makefile                              # Local lint, build-*, test-*, and sync-rocq-switch
├── README.md                             # Operations guide (this file)
├── versions.env                          # Single source of truth for OS, toolchain & digest pins
├── images/
│   ├── creusot-why3/Dockerfile           # Creusot 0.16, Why3, why3find, SMT provers, Rust toolchains
│   ├── faial-drf/Dockerfile              # Digest-pinned multi-stage Faial static DRF analyzer
│   ├── kani/Dockerfile                   # Kani 0.68.0 + CBMC under /opt/kani
│   └── rocq/
│       ├── Dockerfile                    # Locked OCaml 5.3.0 / Rocq 9.3.1 / Flocq / Interval switch
│       └── atome-rocq.opam.switch        # Exact 10-package opam switch export
├── scripts/
│   └── lint.sh                           # SPDX, bash -n, shellcheck, hadolint, YAML & drift audit
└── tests/
    ├── creusot-why3/smoke.sh             # Live VC prove + --replay check
    ├── faial-drf/{smoke.sh,*.cu}         # DRF accept + racy kernel reject check
    ├── kani/smoke.sh                     # Live CBMC harness check
    └── rocq/smoke.sh                     # 10/10 opam pin + Dune/Flocq/Interval build check
```

## License

MIT License ([`LICENSE`](LICENSE)).
