# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

REDIRECT = $(if $(findstring s,$(MAKEFLAGS)),> /dev/null 2>&1, )
QUIET = $(if $(findstring s,$(MAKEFLAGS)),--log-level=NOTICE, )

.PHONY: all tests run clean simulator \
	tests-rv32i tests-rv32e simulator-rv32i simulator-rv32e run-rv32i run-rv32e

all: run

tests: tests-rv32i tests-rv32e

tests-rv32i tests-rv32e: tests-%:
	cmake -S . -B build/$* --toolchain ../../sdk/RVXToolchain.cmake \
		-DCMAKE_BUILD_TYPE=Debug -DRVX_ENABLE_E_EXTENSION=$(if $(filter rv32e,$*),ON,OFF) ${QUIET} ${REDIRECT}
	cmake --build build/$* -j$$(nproc) ${REDIRECT}

run: run-rv32i run-rv32e

run-rv32i run-rv32e: run-%: tests-% simulator-%
	@echo "Running RVX integration tests for $*..."
	../build/$*_zicsr/rvx_simulator build/$*/rvx_integration_tests.mem --max-cycles=10000000

simulator: simulator-rv32i simulator-rv32e

simulator-rv32i simulator-rv32e: simulator-%:
	sh ../build_simulator.sh $*_zicsr

clean:
	rm -rf build
	@echo "RVX integration test artifacts removed."