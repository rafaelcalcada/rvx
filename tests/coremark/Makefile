# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

MAKEFLAGS += --no-print-directory

.PHONY: all quick full build clean

all:
	@echo "Choose 'make quick' for a reference comparison or 'make full' for reporting."

quick:
	@python3 run_benchmarks.py quick

full:
	@python3 run_benchmarks.py full

build:
	@if [ -f build/CMakeCache.txt ]; then \
		cmake -S . -B build; \
	else \
		cmake -S . -B build --toolchain ../../sdk/RVXToolchain.cmake; \
	fi
	@cmake --build build -j$$(nproc)

clean:
	@rm -rf build
	@echo "CoreMark benchmark build artifacts deleted."
