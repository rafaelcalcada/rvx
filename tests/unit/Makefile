# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

MODULES := bus_controller decompressor gpio spi uart timer i2c plic

.PHONY: all clean $(MODULES)

all: $(MODULES)

$(MODULES):
	$(MAKE) -C $@

clean:
	@set -e; for module in $(MODULES); do $(MAKE) -C $$module clean; done
