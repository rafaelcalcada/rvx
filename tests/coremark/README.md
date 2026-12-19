# CoreMark Benchmark for RVX

## Run

From the repository root:

```sh
make -C tests/coremark quick  # Compare against the reference
make -C tests/coremark full   # Produce reportable results
```

- **Quick:** Runs 10 iterations and compares ticks and CoreMark/MHz against
  [`reference.json`](reference.json). Higher tick counts or lower scores fail;
  improvements pass. Scores are displayed to two decimal places, while tick
  counts are exact.
- **Full:** Runs 1000 iterations without a reference comparison. Both seed sets
  must pass validation and run for at least 10 simulated seconds. Report the
  performance score; the validation seed checks correctness.

Both modes run performance and validation seeds for each configuration, check
their CRCs, and print ticks, CoreMark/MHz, and validation status. Full
simulations may take several minutes.

### Updating the reference

RTL changes or GCC compiler updates may affect results. To update the reference, run:

```sh
python3 tests/coremark/run_benchmarks.py quick --record-reference
```

### Cleaning

```sh
make -C tests/coremark clean  # Remove builds and logs
```

Benchmark builds and logs are stored in `tests/coremark/build/<mode>/<isa>/`.

## Configuration

Each run uses 64 KiB firmware memory, a 12 MHz clock, a 12 Mbaud UART, and
`-O2` with the matching `-march` and ABI:

- `rv32e_zicsr`, `rv32ec_zicsr`, `rv32em_zicsr`
- `rv32e_zicsr_zmmul`, `rv32ec_zicsr_zmmul`, `rv32emc_zicsr` (`ilp32e`)
- `rv32i_zicsr`, `rv32ic_zicsr`
- `rv32i_zicsr_zmmul`, `rv32ic_zicsr_zmmul`
- `rv32im_zicsr`, `rv32imc_zicsr`

The M extension includes Zmmul, so it is not listed separately when M is enabled.
E configurations use the reduced-register `ilp32e` ABI.

## Upstream

The source in `upstream/` comes from CoreMark revision
`1f483d5b8316753a742cbf5590caf5bd0a4e4777`. See the
[upstream README](https://github.com/eembc/coremark/blob/1f483d5b8316753a742cbf5590caf5bd0a4e4777/README.md)
for usage and reporting rules.

Upstream notice: Copyright © 2009 EEMBC All rights reserved.
CoreMark is a trademark of EEMBC and EEMBC is a registered trademark of the
Embedded Microprocessor Benchmark Consortium.
