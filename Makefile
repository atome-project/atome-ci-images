# SPDX-License-Identifier: MIT
# Local build, lint, and smoke-test driver for atome-ci-images.
# All OS, toolchain, and digest pins are loaded from versions.env.
include versions.env

CONTAINER_CLI ?= docker
PLATFORM ?= linux/amd64
LOCAL_PREFIX ?= atome-ci-test

.PHONY: help lint build-creusot build-rocq build-faial build-kani build-all \
	test-creusot test-rocq test-faial test-kani test-all sync-rocq-switch

help:
	@echo "atome-ci-images Makefile targets:"
	@echo "  lint              Run SPDX, bash -n, shellcheck, hadolint, and version-drift checks"
	@echo "  build-creusot     Build $(LOCAL_PREFIX)/creusot-why3:$(CREUSOT_MINOR) ($(PLATFORM))"
	@echo "  build-rocq        Build $(LOCAL_PREFIX)/rocq:$(ROCQ_VERSION) ($(PLATFORM))"
	@echo "  build-faial       Build $(LOCAL_PREFIX)/faial-drf:$(FAIAL_VERSION) ($(PLATFORM))"
	@echo "  build-kani        Build $(LOCAL_PREFIX)/kani:$(KANI_MINOR) ($(PLATFORM))"
	@echo "  build-all         Build all 4 CI images locally"
	@echo "  test-creusot      Run non-decoy smoke test inside creusot-why3"
	@echo "  test-rocq         Run non-decoy smoke test inside rocq"
	@echo "  test-faial        Run non-decoy DRF + race smoke test inside faial-drf"
	@echo "  test-kani         Run non-decoy smoke test inside kani"
	@echo "  test-all          Run all 4 container smoke tests"
	@echo "  sync-rocq-switch  Copy ../atome-core/rocq/atome-rocq.opam.switch into images/rocq/"
	@echo ""
	@echo "Overrides: CONTAINER_CLI=$(CONTAINER_CLI) PLATFORM=$(PLATFORM) LOCAL_PREFIX=$(LOCAL_PREFIX)"

lint:
	./scripts/lint.sh

build-creusot:
	$(CONTAINER_CLI) build --platform "$(PLATFORM)" \
		-f images/creusot-why3/Dockerfile \
		--build-arg UBUNTU_VERSION="$(UBUNTU_VERSION)" \
		--build-arg UPSTREAM_MIRROR_TAG="$(UPSTREAM_MIRROR_TAG)" \
		--build-arg CREUSOT_TAG="$(CREUSOT_TAG)" \
		--build-arg CREUSOT_VERSION="$(CREUSOT_VERSION)" \
		--build-arg CREUSOT_COMMIT="$(CREUSOT_COMMIT)" \
		--build-arg WHY3_COMMIT="$(WHY3_COMMIT)" \
		--build-arg WHY3_TARBALL_SHA256="$(WHY3_TARBALL_SHA256)" \
		--build-arg RUST_NIGHTLY="$(RUST_NIGHTLY)" \
		--build-arg RUSTUP_VERSION="$(RUSTUP_VERSION)" \
		--build-arg RUSTUP_INIT_SHA256="$(RUSTUP_INIT_SHA256)" \
		-t "$(LOCAL_PREFIX)/creusot-why3:$(CREUSOT_MINOR)" .

build-rocq:
	$(CONTAINER_CLI) build --platform "$(PLATFORM)" \
		-f images/rocq/Dockerfile \
		--build-arg UBUNTU_VERSION="$(UBUNTU_VERSION)" \
		--build-arg UPSTREAM_MIRROR_TAG="$(UPSTREAM_MIRROR_TAG)" \
		--build-arg OCAML_ROCQ_VERSION="$(OCAML_ROCQ_VERSION)" \
		--build-arg ROCQ_VERSION="$(ROCQ_VERSION)" \
		--build-arg FLOCQ_VERSION="$(FLOCQ_VERSION)" \
		--build-arg INTERVAL_VERSION="$(INTERVAL_VERSION)" \
		--build-arg COQUELICOT_VERSION="$(COQUELICOT_VERSION)" \
		-t "$(LOCAL_PREFIX)/rocq:$(ROCQ_VERSION)" .

build-faial:
	$(CONTAINER_CLI) build --platform "$(PLATFORM)" \
		-f images/faial-drf/Dockerfile \
		--build-arg UBUNTU_VERSION="$(UBUNTU_VERSION)" \
		--build-arg FAIAL_VERSION="$(FAIAL_VERSION)" \
		--build-arg FAIAL_UPSTREAM_IMAGE="$(FAIAL_UPSTREAM_IMAGE)" \
		-t "$(LOCAL_PREFIX)/faial-drf:$(FAIAL_VERSION)" .

build-kani:
	$(CONTAINER_CLI) build --platform "$(PLATFORM)" \
		-f images/kani/Dockerfile \
		--build-arg UBUNTU_VERSION="$(UBUNTU_VERSION)" \
		--build-arg KANI_VERSION="$(KANI_VERSION)" \
		--build-arg RUSTUP_VERSION="$(RUSTUP_VERSION)" \
		--build-arg RUSTUP_INIT_SHA256="$(RUSTUP_INIT_SHA256)" \
		-t "$(LOCAL_PREFIX)/kani:$(KANI_MINOR)" .

build-all: build-creusot build-rocq build-faial build-kani

test-creusot:
	$(CONTAINER_CLI) run --rm --platform "$(PLATFORM)" \
		-e HOME=/tmp/gha-fake-home \
		-v "$(CURDIR)/tests/creusot-why3:/tests:ro" \
		"$(LOCAL_PREFIX)/creusot-why3:$(CREUSOT_MINOR)" bash /tests/smoke.sh

test-rocq:
	$(CONTAINER_CLI) run --rm --platform "$(PLATFORM)" \
		-e HOME=/tmp/gha-fake-home \
		-v "$(CURDIR)/tests/rocq:/tests:ro" \
		"$(LOCAL_PREFIX)/rocq:$(ROCQ_VERSION)" bash /tests/smoke.sh

test-faial:
	$(CONTAINER_CLI) run --rm --platform "$(PLATFORM)" \
		-e HOME=/tmp/gha-fake-home \
		-v "$(CURDIR)/tests/faial-drf:/tests:ro" \
		"$(LOCAL_PREFIX)/faial-drf:$(FAIAL_VERSION)" bash /tests/smoke.sh

test-kani:
	$(CONTAINER_CLI) run --rm --platform "$(PLATFORM)" \
		-e HOME=/tmp/gha-fake-home \
		-v "$(CURDIR)/tests/kani:/tests:ro" \
		"$(LOCAL_PREFIX)/kani:$(KANI_MINOR)" bash /tests/smoke.sh

test-all: test-creusot test-rocq test-faial test-kani

sync-rocq-switch:
	@test -f ../atome-core/rocq/atome-rocq.opam.switch || { \
		echo "error: ../atome-core/rocq/atome-rocq.opam.switch not found" >&2; exit 1; }
	cp ../atome-core/rocq/atome-rocq.opam.switch images/rocq/atome-rocq.opam.switch
	@echo "Synced images/rocq/atome-rocq.opam.switch from ../atome-core"
