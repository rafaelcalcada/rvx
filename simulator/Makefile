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
	@echo "Building RVX Simulator..."
	cmake -S . -B "$(BUILD_DIR)" -DCMAKE_BUILD_TYPE=Release \
		-DENABLE_E="$(ENABLE_E)" \
		-DENABLE_C="$(ENABLE_C)" -DENABLE_M="$(ENABLE_M)" \
		-DENABLE_ZMMUL="$(ENABLE_ZMMUL)" -DRVX_OUTPUT_DIR:STRING="$(OUTPUT_DIR)" ${QUIET} ${REDIRECT}
	cmake --build "$(BUILD_DIR)" -j$$(nproc) ${REDIRECT}

install: build
	@echo "Installing RVX Simulator at ${HOME}/.local..."
	cmake --install "$(BUILD_DIR)" --prefix "${HOME}/.local" ${REDIRECT}

clean:
	@if [ "$(BUILD_DIR)" = "build" ]; then \
		if [ -f "$(BUILD_DIR)/CMakeCache.txt" ]; then \
			cmake --build "$(BUILD_DIR)" --target clean; \
		fi; \
		rm -rf -- build verilated; \
	elif [ -f "$(BUILD_DIR)/CMakeCache.txt" ]; then \
		cmake --build "$(BUILD_DIR)" --target clean; \
	else \
		echo "No CMake build found in $(BUILD_DIR)" >&2; exit 1; \
	fi
	@echo "RVX Simulator build artifacts removed."
