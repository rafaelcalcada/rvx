# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

REDIRECT = $(if $(findstring s,$(MAKEFLAGS)),> /dev/null 2>&1, )
QUIET = $(if $(findstring s,$(MAKEFLAGS)),--log-level=NOTICE, )

ARCHES = rv32i rv32e rv32ic rv32ec

.PHONY: all tests run clean simulator \
	$(addprefix tests-,$(ARCHES)) $(addprefix simulator-,$(ARCHES)) $(addprefix run-,$(ARCHES))

all: run

tests: $(addprefix tests-,$(ARCHES))

$(addprefix tests-,$(ARCHES)): tests-%:
	cmake -S . -B build/$* --toolchain ../../sdk/RVXToolchain.cmake \
		-DCMAKE_BUILD_TYPE=Debug -DRVX_ENABLE_E_EXTENSION=$(if $(filter rv32e rv32ec,$*),ON,OFF) \
		-DRVX_ENABLE_C_EXTENSION=$(if $(filter rv32ic rv32ec,$*),ON,OFF) ${QUIET} ${REDIRECT}
	cmake --build build/$* -j$$(nproc) ${REDIRECT}

run: $(addprefix run-,$(ARCHES))

$(addprefix run-,$(ARCHES)): run-%: tests-% simulator-%
	@echo "Running RVX integration tests for $*..."
	../build/$*_zicsr/rvx_simulator build/$*/rvx_integration_tests.mem --max-cycles=10000000

simulator: $(addprefix simulator-,$(ARCHES))

$(addprefix simulator-,$(ARCHES)): simulator-%:
	sh ../build_simulator.sh $*_zicsr

clean:
	rm -rf build
	@echo "RVX integration test artifacts removed."