# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

REDIRECT = $(if $(findstring s,$(firstword -$(MAKEFLAGS))),> /dev/null, )
QUIET = $(if $(findstring s,$(firstword -$(MAKEFLAGS))),--log-level=NOTICE, )

BUILD_DIR ?= build
OUTPUT_DIR ?= $(BUILD_DIR)
ENABLE_E ?= OFF
ENABLE_C ?= ON
ENABLE_M ?= ON
ENABLE_ZMMUL ?= ON

.PHONY: all build install clean

all: build

build:
	@echo "Building RVX Simulator with extensions: E=$(ENABLE_E) C=$(ENABLE_C) M=$(ENABLE_M) ZMMUL=$(ENABLE_ZMMUL)..."
	cmake -S . -B "$(BUILD_DIR)" -DCMAKE_BUILD_TYPE=Release \
		-DENABLE_E="$(ENABLE_E)" \
		-DENABLE_C="$(ENABLE_C)" -DENABLE_M="$(ENABLE_M)" \
		-DENABLE_ZMMUL="$(ENABLE_ZMMUL)" -DRVX_OUTPUT_DIR:STRING="$(OUTPUT_DIR)" ${QUIET} ${REDIRECT}
	cmake --build "$(BUILD_DIR)" -j$$(nproc) ${REDIRECT}

install: build
	@echo "Installing RVX Simulator at ${HOME}/.local..."
	cmake --install "$(BUILD_DIR)" --prefix "${HOME}/.local" ${REDIRECT}

clean:
	@set -eu; \
	if [ -z "$(BUILD_DIR)" ] || [ -z "$(OUTPUT_DIR)" ]; then \
		echo "BUILD_DIR and OUTPUT_DIR must not be empty" >&2; exit 1; \
	fi; \
	abs=$$(realpath -m -- "$(BUILD_DIR)"); \
	simulator_dir=$$(pwd -P); \
	if [ "$$abs" = / ]; then \
		echo "Refusing to remove the root directory" >&2; exit 1; \
	fi; \
	case "$$simulator_dir/" in "$$abs"/*) \
		echo "Refusing to remove '$(BUILD_DIR)': it contains the simulator directory" >&2; exit 1;; \
	esac; \
	if [ -e "$(BUILD_DIR)" ] || [ -L "$(BUILD_DIR)" ]; then \
		cache="$(BUILD_DIR)/CMakeCache.txt"; \
		if [ ! -f "$$cache" ] || ! grep -Fxq 'CMAKE_PROJECT_NAME:STATIC=rvx_simulator' "$$cache"; then \
			echo "Refusing to remove '$(BUILD_DIR)': not an RVX simulator build directory" >&2; exit 1; \
		fi; \
		cache_dir=$$(sed -n 's/^CMAKE_CACHEFILE_DIR:INTERNAL=//p' "$$cache"); \
		cache_source=$$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$$cache"); \
		if [ -z "$$cache_dir" ] || [ -z "$$cache_source" ] || \
			[ "$$(realpath -m -- "$$cache_dir")" != "$$abs" ] || \
			[ "$$(realpath -m -- "$$cache_source")" != "$$simulator_dir" ]; then \
			echo "Refusing to remove '$(BUILD_DIR)': CMake cache does not match this build" >&2; exit 1; \
		fi; \
	fi; \
	rm -rf -- "$(BUILD_DIR)" verilated; \
	rm -f -- "$(OUTPUT_DIR)/rvx_simulator"; \
	echo "RVX Simulator build artifacts removed."
