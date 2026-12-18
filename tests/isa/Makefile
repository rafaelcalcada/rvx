# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

MAKEFLAGS += --no-print-directory

ACT_DIR ?= $(HOME)/riscv-arch-test
SIMULATOR_DIR := ../../simulator
SIMULATOR ?= $(SIMULATOR_DIR)/build/rvx_simulator
OBJCOPY ?= riscv32-unknown-elf-objcopy
OUTPUT_DIR ?= test_output
MAX_CYCLES ?= 500000
EXTENSIONS ?= I,M,Zca,Zicsr,Zmmul,Sm
BUNDLE_PATH ?= $(HOME)/.local/share/gem/bundle
export BUNDLE_PATH

empty :=
space := $(empty) $(empty)
comma := ,
EXTENSION_LIST := $(subst $(comma),$(space),$(strip $(EXTENSIONS)))
RV32_CONFIG ?= $(abspath rvx-act-config/rv32i/test_config.yaml)
RV32E_ACT_WORKDIR ?= work/E-Zmmul

ACT_WORKDIR ?= work/$(if $(EXTENSION_LIST),$(subst $(space),-,$(EXTENSION_LIST)),all)

ACT_CONFIG := $(RV32_CONFIG)
ACT_CONFIG_NAME ?= rvx-rv32i

ACT_ELF_DIR := $(ACT_DIR)/$(ACT_WORKDIR)/$(ACT_CONFIG_NAME)/elfs

.PHONY: all build run check-act4 clean clean-all test-e test-m test-zmmul

all: run test-e

run: build
	python3 run_tests.py \
		--simulator "$(SIMULATOR)" \
		--objcopy "$(OBJCOPY)" \
		--elf-dir "$(ACT_ELF_DIR)" \
		--output-dir "$(OUTPUT_DIR)" \
		--max-cycles "$(MAX_CYCLES)" \
		--tohost-address 0x200ff0

build: check-act4
	$(MAKE) -C $(SIMULATOR_DIR) -j$(nproc)
	$(MAKE) -C $(ACT_DIR) elfs \
		CONFIG_FILES="$(ACT_CONFIG)" \
		EXTENSIONS="$(EXTENSIONS)" \
		WORKDIR=$(ACT_WORKDIR)

check-act4:
	@test -f "$(ACT_DIR)/Makefile" || { \
		echo "RISC-V ACT4 source is unavailable: $(ACT_DIR)/Makefile" >&2; \
		exit 1; \
	}

test-i:
	$(MAKE) EXTENSIONS=I run

test-c:
	$(MAKE) EXTENSIONS=Zca run

test-zca:
	$(MAKE) EXTENSIONS=Zca run

test-e: check-act4
	python3 rvx-act-config/rv32e/prepare_rv32e_config.py "$(OUTPUT_DIR)/act-rv32e"
	$(MAKE) -C $(SIMULATOR_DIR) -j$(nproc) ENABLE_E=ON
	$(MAKE) -C "$(ACT_DIR)" \
		--eval='.PHONY: rvx-e-elfs' \
		--eval='rvx-e-elfs: tests ; $$(UV_RUN) python "$$(RVX_E_BUILDER)" "$$(RVX_E_CONFIG)" "$$(RVX_E_OVERLAY)" "$$(WORKDIR)" "$$(JOBS)" "$$(RVX_E_MANIFEST)"' \
		rvx-e-elfs \
		EXTENSIONS=E,Zmmul WORKDIR="$(RV32E_ACT_WORKDIR)" \
		RVX_E_CONFIG="$(abspath $(OUTPUT_DIR)/act-rv32e/test_config.yaml)" \
		RVX_E_OVERLAY="$(abspath rvx-act-config/rv32e/arch_overlay)" \
		RVX_E_BUILDER="$(abspath rvx-act-config/rv32e/build_tests.py)" \
		RVX_E_MANIFEST="$(abspath $(OUTPUT_DIR)/act-rv32e/elfs.txt)"
	python3 run_tests.py \
		--simulator "$(SIMULATOR)" \
		--objcopy "$(OBJCOPY)" \
		--elf-dir "$(if $(filter /%,$(RV32E_ACT_WORKDIR)),$(RV32E_ACT_WORKDIR),$(ACT_DIR)/$(RV32E_ACT_WORKDIR))/rvx-rv32e/elfs" \
		--elf-manifest "$(OUTPUT_DIR)/act-rv32e/elfs.txt" \
		--output-dir "$(OUTPUT_DIR)" \
		--max-cycles "$(MAX_CYCLES)" \
		--tohost-address 0x200ff0

test-zmmul:
	$(MAKE) EXTENSIONS=Zmmul run

test-m:
	$(MAKE) EXTENSIONS=M run

test-zicsr:
	$(MAKE) EXTENSIONS=Zicsr run

test-sm:
	$(MAKE) EXTENSIONS=Sm run

clean:
	rm -rf "$(OUTPUT_DIR)" "$(ACT_DIR)/work"
	@echo "RISC-V ISA test artifacts removed."

clean-all: clean
	$(MAKE) -C $(SIMULATOR_DIR) clean
