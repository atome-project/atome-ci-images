# SPDX-License-Identifier: MIT
# Container image: ghcr.io/atome-project/kani:0.68
# Installs stable Rust, Kani, and its CBMC backend under /opt/{rustup,cargo,kani}
# with /usr/local/bin symlinks so GitHub Actions $HOME overrides work cleanly.
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

ARG KANI_VERSION=0.68.0

LABEL org.opencontainers.image.source="https://github.com/atome-project/atome-ci-images" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="atome-kani" \
      org.opencontainers.image.description="Kani ${KANI_VERSION} and CBMC bounded model checker for ATOME CI" \
      org.opencontainers.image.version="${KANI_VERSION}"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive \
    RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    KANI_HOME=/opt/kani \
    PATH="/opt/cargo/bin:/usr/local/bin:${PATH}"

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential \
      ca-certificates \
      clang \
      curl \
      git \
      libhdf5-dev \
      make \
      pkg-config \
      python3 \
      shellcheck \
    && rm -rf /var/lib/apt/lists/*

# Install stable Rust + pinned Kani CLI, download CBMC into KANI_HOME (/opt/kani),
# expose symlinks in /usr/local/bin, and prune cargo registry caches.
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y \
      --no-modify-path \
      --default-toolchain stable \
      --profile minimal \
    && rustup component add --toolchain stable rustfmt clippy \
    && cargo install --locked kani-verifier --version "${KANI_VERSION}" \
    && cargo kani setup \
    && ln -sf /opt/cargo/bin/cargo-kani /usr/local/bin/cargo-kani \
    && ln -sf /opt/cargo/bin/kani /usr/local/bin/kani \
    && rm -rf /opt/cargo/registry/cache /opt/cargo/registry/src /opt/cargo/git \
    && chmod -R a+rX /opt/rustup /opt/cargo /opt/kani \
    && cargo kani --version

WORKDIR /workspace
