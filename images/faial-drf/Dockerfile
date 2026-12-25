# SPDX-License-Identifier: MIT
# Container image: ghcr.io/atome-project/faial-drf:2026.12
# Multi-stage copy of prebuilt Faial static DRF tools from a digest-pinned
# upstream image into a clean Ubuntu base (/opt/faial on PATH).
ARG FAIAL_UPSTREAM_IMAGE=registry.gitlab.com/umb-svl/faial/faial-tools@sha256:e9253e9e5c451cec486ba69f8a46521424a0974832514cc3403ffd7c5b5abcb8
ARG UBUNTU_VERSION=24.04

FROM ${FAIAL_UPSTREAM_IMAGE} AS faial-upstream

FROM ubuntu:${UBUNTU_VERSION}

ARG FAIAL_VERSION=2026.12

LABEL org.opencontainers.image.source="https://github.com/atome-project/atome-ci-images" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="atome-faial-drf" \
      org.opencontainers.image.description="Faial static data-race freedom analyzer for CUDA kernels in ATOME CI" \
      org.opencontainers.image.version="${FAIAL_VERSION}"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates \
      clang \
      git \
      make \
      python3 \
      shellcheck \
    && rm -rf /var/lib/apt/lists/*

# Copy only the prebuilt Faial toolkit from the digest-pinned upstream stage.
COPY --from=faial-upstream /opt/faial /opt/faial

ENV PATH="/opt/faial:${PATH}"

# Verify faial-drf is executable and world-readable under non-root CI users.
RUN chmod -R a+rX /opt/faial \
    && test -x /opt/faial/faial-drf \
    && (faial-drf --version || faial-drf --help)

WORKDIR /workspace
