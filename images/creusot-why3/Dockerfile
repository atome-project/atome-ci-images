# SPDX-License-Identifier: MIT
# Container image: ghcr.io/atome-project/creusot-why3:0.16
# Installs Rust (stable + pinned nightly), Creusot, Why3, why3find, and SMT
# provers under /opt/* so GitHub Actions $HOME overrides never break lookups.
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

ARG CREUSOT_TAG=v0.16.0
ARG CREUSOT_VERSION=0.16.0
ARG CREUSOT_COMMIT=bd2a1c60706e73bbf0ab720f2399467d5d22ec8c
ARG RUST_NIGHTLY=nightly-2026-10-26
ARG PROVERS_PARALLELISM=4

LABEL org.opencontainers.image.source="https://github.com/atome-project/atome-ci-images" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="atome-creusot-why3" \
      org.opencontainers.image.description="Creusot ${CREUSOT_VERSION}, Why3, why3find, SMT provers, and pinned Rust toolchains for ATOME CI" \
      org.opencontainers.image.version="${CREUSOT_VERSION}"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive \
    RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    OPAMROOT=/opt/opam \
    XDG_DATA_HOME=/opt/creusot/share \
    XDG_CONFIG_HOME=/opt/creusot/config \
    XDG_CACHE_HOME=/opt/creusot/cache \
    CREUSOT_DATA_HOME=/opt/creusot/share/creusot \
    PATH="/opt/cargo/bin:/opt/creusot/share/creusot/bin:/usr/local/bin:${PATH}"

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
      autoconf \
      bubblewrap \
      build-essential \
      bzip2 \
      ca-certificates \
      clang \
      cmake \
      curl \
      git \
      libgmp-dev \
      libhdf5-dev \
      libzmq3-dev \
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
      zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# Separate Rust toolchain layer so Creusot commit bumps reuse cached rustup downloads.
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y \
      --no-modify-path \
      --default-toolchain stable \
      --profile minimal \
    && rustup component add --toolchain stable rustfmt clippy \
    && rustup toolchain install "${RUST_NIGHTLY}" \
      --profile minimal \
      --component rustfmt,clippy,rustc-dev,llvm-tools \
    && chmod -R a+rX /opt/rustup

# Build Creusot, Why3, why3find, and SMT provers from the commit-verified tag,
# then verify every expected binary/config before pruning caches and relaxing
# permissions for non-root CI container users.
RUN opam init --bare --disable-sandboxing --no-setup -y \
    && opam --cli=2.1 var --global in-creusot-ci=true \
    && git clone --branch "${CREUSOT_TAG}" --depth 1 \
      https://github.com/creusot-rs/creusot.git /tmp/creusot \
    && ACTUAL_COMMIT="$(git -C /tmp/creusot rev-parse HEAD)" \
    && test "${ACTUAL_COMMIT}" = "${CREUSOT_COMMIT}" \
    && env -C /tmp/creusot ./INSTALL why3 prelude cargo-creusot creusot-rustc provers why3-conf \
      --provers-parallelism "${PROVERS_PARALLELISM}" \
    && ln -sf /opt/cargo/bin/cargo-creusot /usr/local/bin/cargo-creusot \
    && test -x /usr/local/bin/cargo-creusot \
    && test -x "${CREUSOT_DATA_HOME}/bin/why3" \
    && test -x "${CREUSOT_DATA_HOME}/bin/why3find" \
    && test -x "${CREUSOT_DATA_HOME}/bin/alt-ergo" \
    && test -x "${CREUSOT_DATA_HOME}/bin/z3" \
    && test -x "${CREUSOT_DATA_HOME}/bin/cvc4" \
    && test -x "${CREUSOT_DATA_HOME}/bin/cvc5" \
    && test -x "${CREUSOT_DATA_HOME}/bin/colibri2" \
    && test -x "${CREUSOT_DATA_HOME}/toolchains/${RUST_NIGHTLY}/bin/creusot-rustc" \
    && test -f "${XDG_CONFIG_HOME}/creusot/why3.conf" \
    && test -f "${CREUSOT_DATA_HOME}/creusot_why3.conf" \
    && rm -rf /tmp/creusot \
    && opam clean --all-switches --download-cache --logs --repo-cache \
    && rm -rf /opt/cargo/registry/cache /opt/cargo/registry/src /opt/cargo/git \
    && chmod -R a+rX /opt/cargo /opt/opam /opt/creusot \
    && chmod -R a+rwX /opt/creusot/config /opt/creusot/cache

WORKDIR /workspace
