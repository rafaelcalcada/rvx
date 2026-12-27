# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

.PHONY: all unit act4 integration coremark clean

all: unit act4 integration coremark

unit act4 integration:
	$(MAKE) -C $@

coremark:
	$(MAKE) -C coremark quick

clean:
	$(MAKE) -C unit clean
	$(MAKE) -C act4 clean
	$(MAKE) -C integration clean
	$(MAKE) -C coremark clean
	rm -rf build
