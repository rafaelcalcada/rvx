# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

.PHONY: all clean

all:
	$(MAKE) -C testbenches/bus_controller
	$(MAKE) -C testbenches/decompressor
	$(MAKE) -C testbenches/gpio
	$(MAKE) -C testbenches/spi
	$(MAKE) -C testbenches/uart
	$(MAKE) -C testbenches/timer
	$(MAKE) -C testbenches/i2c
	$(MAKE) -C testbenches/plic
	$(MAKE) -C isa
	$(MAKE) -C sdk
	$(MAKE) -C coremark quick

clean:
	$(MAKE) -C testbenches/bus_controller clean
	$(MAKE) -C testbenches/decompressor clean
	$(MAKE) -C testbenches/gpio clean
	$(MAKE) -C testbenches/spi clean
	$(MAKE) -C testbenches/uart clean
	$(MAKE) -C testbenches/timer clean
	$(MAKE) -C testbenches/i2c clean
	$(MAKE) -C testbenches/plic clean
	$(MAKE) -C isa clean-all
	$(MAKE) -C sdk clean-all
	$(MAKE) -C coremark clean
