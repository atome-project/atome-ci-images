# SPDX-License-Identifier: MIT
# Container image: ghcr.io/atome-project/rocq:9.3.1
# Builds an isolated OCaml/opam switch under /opt/opam pinned to the exact 10
# tracked packages in images/rocq/atome-rocq.opam.switch ($HOME-override safe).
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

ARG OCAML_ROCQ_VERSION=5.3.0
ARG ROCQ_VERSION=9.3.1
ARG ROCQ_SWITCH=atome-rocq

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

# Copy only the switch lock before initializing opam so unrelated repo edits hit cache.
COPY images/rocq/atome-rocq.opam.switch /opt/atome-rocq.opam.switch

# Install exact versions of the 10 tracked packages from the switch lock via an array
# to avoid shell word-splitting on package specs.
RUN opam init --bare --disable-sandboxing --no-setup -y \
    && opam switch create "${ROCQ_SWITCH}" "ocaml-base-compiler.${OCAML_ROCQ_VERSION}" --yes \
    && opam repo add --switch="${ROCQ_SWITCH}" --this-switch --set-default coq-released https://rocq-prover.org/opam/released \
    && opam repo list --switch="${ROCQ_SWITCH}" \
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
