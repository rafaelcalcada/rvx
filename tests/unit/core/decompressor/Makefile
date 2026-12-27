.PHONY: all clean

QUIET = $(if $(findstring s,$(MAKEFLAGS)),--quiet)

all:
	@echo "Building RVX core decompressor testbench..."
	verilator -f verilator_args.vc --trace-fst --cc --exe --build rvx_core_decompressor_tb.c \
		--Mdir verilated -o rvx_core_decompressor_tb rvx_core_decompressor_tb.v $(QUIET)
	./verilated/rvx_core_decompressor_tb

clean:
	rm -rf verilated rvx_core_decompressor.fst
	@echo "RVX core decompressor testbench build artifacts removed."
