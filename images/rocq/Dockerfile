# SPDX-License-Identifier: MIT
# Container image: ghcr.io/atome-project/rocq:9.3.1
# Builds an isolated OCaml/opam switch under /opt/opam pinned to the exact 10
# tracked packages in images/rocq/atome-rocq.opam.switch ($HOME-override safe).
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

ARG OCAML_ROCQ_VERSION=5.3.0
ARG ROCQ_VERSION=9.3.1
ARG ROCQ_SWITCH=atome-rocq
ARG FLOCQ_VERSION=4.2.2
ARG INTERVAL_VERSION=4.11.5
ARG COQUELICOT_VERSION=3.4.5
ARG UPSTREAM_MIRROR_TAG=upstream-mirror-2026.12

LABEL org.opencontainers.image.source="https://github.com/atome-project/atome-ci-images" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="atome-rocq" \
      org.opencontainers.image.description="Locked Rocq ${ROCQ_VERSION}, Flocq, and Interval opam switch for ATOME CI" \
      org.opencontainers.image.version="${ROCQ_VERSION}"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive \
    OPAMROOT=/opt/opam \
    OPAMSWITCH="${ROCQ_SWITCH}" \
    OPAMYES=1 \
    ROCQ_SWITCH="${ROCQ_SWITCH}" \
    PATH="/opt/opam/${ROCQ_SWITCH}/bin:${PATH}"

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
      bubblewrap \
      build-essential \
      bzip2 \
      ca-certificates \
      clang \
      curl \
      git \
      libgmp-dev \
      m4 \
      make \
      opam \
      patch \
      pkg-config \
      python3 \
      rsync \
      shellcheck \
      unzip \
      xz-utils \
    && rm -rf /var/lib/apt/lists/*

# Build the OCaml compiler switch in its own layer so lockfile/mirror updates
# reuse the cached compiler build.
# hadolint ignore=DL3059
RUN opam init --bare --disable-sandboxing --no-setup -y \
    && opam switch create "${ROCQ_SWITCH}" "ocaml-base-compiler.${OCAML_ROCQ_VERSION}" --yes

# Copy only the switch lock before installing Rocq packages so unrelated repo edits hit cache.
COPY images/rocq/atome-rocq.opam.switch /opt/atome-rocq.opam.switch

# Pre-seed Inria-hosted tarballs from the checksum-verified GitHub Release mirror
# (with upstream fallback), then install exact versions of the 10 tracked packages.
RUN opam repo add --switch="${ROCQ_SWITCH}" --this-switch --set-default coq-released https://rocq-prover.org/opam/released \
    && opam repo list --switch="${ROCQ_SWITCH}" \
    && MIRROR_BASE="https://github.com/atome-project/atome-ci-images/releases/download/${UPSTREAM_MIRROR_TAG}" \
    && ENTRIES=( \
      "flocq-${FLOCQ_VERSION}.tar.gz|https://flocq.gitlabpages.inria.fr/releases/flocq-${FLOCQ_VERSION}.tar.gz|8afd91b74133dcce17a78aa923ad7fcedefeb46bf1f71b78e4e4c1900b936ebe5129924c7353c2728b4879601b44686ece98af89e2e779199bd3ccb77139c6f9" \
      "interval-${INTERVAL_VERSION}.tar.gz|https://coqinterval.gitlabpages.inria.fr/releases/interval-${INTERVAL_VERSION}.tar.gz|0b24d5f934c83c80cd5f4e4192da71ccdc270757770c888204c13d252b4a5e2709f8488c080c6e796834d3c004969dd692b230539dcad16b1c6f85d852ec1009" \
      "coquelicot-${COQUELICOT_VERSION}.tar.gz|https://coquelicot.gitlabpages.inria.fr/releases/coquelicot-${COQUELICOT_VERSION}.tar.gz|6a94f674715175347ff9938f8ac0f6e865c0019e6b6317d292e4c9d7e30df7ebd41dfe48205a61f66c0bde0da1702d9831161439189dbc8337524d51f05e1a99" \
    ) \
    && for entry in "${ENTRIES[@]}"; do \
      IFS='|' read -r fname upstream_url sha512 <<< "${entry}"; \
      cache_dir="${OPAMROOT}/download-cache/sha512/${sha512:0:2}"; \
      dest="${cache_dir}/${sha512}"; \
      mkdir -p "${cache_dir}"; \
      if [[ -f "${dest}" ]] && printf '%s  %s\n' "${sha512}" "${dest}" | sha512sum -c --status -; then \
        continue; \
      fi; \
      tmp="$(mktemp)"; \
      ok=0; \
      for url in "${MIRROR_BASE}/${fname}" "${upstream_url}"; do \
        if curl -fsSL --connect-timeout 10 --max-time 30 --retry 2 --retry-delay 3 "${url}" -o "${tmp}"; then \
          if printf '%s  %s\n' "${sha512}" "${tmp}" | sha512sum -c --status -; then \
            mv -f "${tmp}" "${dest}"; \
            echo "Pre-seeded ${fname} from ${url}"; \
            ok=1; \
            break; \
          fi; \
          echo "note: checksum mismatch for ${fname} from ${url}" >&2; \
        else \
          echo "note: failed to fetch ${fname} from ${url}" >&2; \
        fi; \
        rm -f "${tmp}"; \
      done; \
      if [[ "${ok}" -ne 1 ]]; then \
        echo "error: could not fetch checksum-valid ${fname} from mirror or upstream" >&2; \
        exit 1; \
      fi; \
    done \
    && PKGS="$(python3 -c 'import pathlib, re; text = pathlib.Path("/opt/atome-rocq.opam.switch").read_text(encoding="utf-8"); block = re.search(r"installed:\s*\[(.*?)\]", text, flags=re.DOTALL).group(1); tracked = {"rocq-core", "rocq-runtime", "rocq-prover", "rocq-stdlib", "coq-flocq", "coq-interval", "coq-coquelicot", "rocq-mathcomp-ssreflect", "rocq-bignums", "dune"}; print(" ".join(sorted(f"{n}.{v}" for t in re.findall(r"\"([^\"]+)\"", block) for n, v in [t.split(".", 1)] if n in tracked)))')" \
    && echo "Installing locked packages: ${PKGS}" \
    && read -r -a PKG_ARRAY <<< "${PKGS}" \
    && opam install --switch="${ROCQ_SWITCH}" --yes --jobs="$(nproc)" "${PKG_ARRAY[@]}" \
    && opam clean --all-switches --download-cache --logs --repo-cache \
    && chmod -R a+rX /opt/opam \
    && rocq --version \
    && dune --version \
    && opam list --switch="${ROCQ_SWITCH}" --color=never --installed --short

WORKDIR /workspace
