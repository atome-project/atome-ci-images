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
ARG RUSTUP_VERSION=1.29.4
ARG RUSTUP_INIT_SHA256=dd881cd289f588cae10e098b675fe77e2dc66cba7246a2ef2381f33a0f363c13
ARG PROVERS_PARALLELISM=4
ARG WHY3_COMMIT=05bf4ddf55cb3042f34c3bc0ed3aff56a226978a
ARG WHY3_TARBALL_SHA256=94c83fd5b71c201c7def292fbc30596aaf51be48c1e4b923f7e29d1c3c83a4be
ARG UPSTREAM_MIRROR_TAG=upstream-mirror-2026.12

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
RUN curl -fsSL "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
      -o /tmp/rustup-init \
    && printf '%s  %s\n' "${RUSTUP_INIT_SHA256}" /tmp/rustup-init | sha256sum -c - \
    && chmod +x /tmp/rustup-init \
    && /tmp/rustup-init -y \
      --no-modify-path \
      --default-toolchain stable \
      --profile minimal \
    && rm -f /tmp/rustup-init \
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
    && WHY3_UPSTREAM_URL="git+https://gitlab.inria.fr/why3/why3.git#${WHY3_COMMIT}" \
    && grep -qF "${WHY3_UPSTREAM_URL}" /tmp/creusot/creusot-deps.opam \
    && WHY3_MIRROR_URL="https://github.com/atome-project/atome-ci-images/releases/download/${UPSTREAM_MIRROR_TAG}/why3-${WHY3_COMMIT}.tar.gz" \
    && if curl -fsSL --connect-timeout 10 --max-time 60 --retry 2 --retry-delay 3 "${WHY3_MIRROR_URL}" -o /tmp/why3.tar.gz; then \
      printf '%s  %s\n' "${WHY3_TARBALL_SHA256}" /tmp/why3.tar.gz | sha256sum -c -; \
      rm -rf /tmp/why3-src; \
      mkdir -p /tmp/why3-src; \
      tar -xzf /tmp/why3.tar.gz --strip-components=1 -C /tmp/why3-src; \
      test -f /tmp/why3-src/opam/why3.opam; \
      test -x /tmp/why3-src/autogen.sh; \
      env -C /tmp/why3-src ./autogen.sh; \
      sed -i "s|${WHY3_UPSTREAM_URL}|file:///tmp/why3-src|g" /tmp/creusot/creusot-deps.opam; \
      grep -q 'file:///tmp/why3-src' /tmp/creusot/creusot-deps.opam; \
      echo "Using checksum-verified Why3 mirror tarball (${WHY3_COMMIT})"; \
    else \
      echo "note: Why3 mirror unavailable at ${WHY3_MIRROR_URL}; falling back to upstream gitlab.inria.fr" >&2; \
    fi \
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
    && rm -rf /tmp/creusot /tmp/why3-src /tmp/why3.tar.gz \
    && opam clean --all-switches --download-cache --logs --repo-cache \
    && rm -rf /opt/cargo/registry/cache /opt/cargo/registry/src /opt/cargo/git \
    && rm -rf /opt/creusot/cache/* \
    && mkdir -p /opt/creusot/cache \
    && chmod -R a+rX /opt/cargo /opt/opam /opt/creusot \
    && chmod 1777 /opt/creusot/cache

WORKDIR /workspace
