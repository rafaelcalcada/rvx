#!/usr/bin/env python3
"""Convert ACT4 ELFs to RVX memory images and run them on the simulator."""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path


def parse_address(value: str) -> int:
    try:
        address = int(value, 0)
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"invalid address: {value}") from exc
    if not 0 <= address <= 0xFFFFFFFF:
        raise argparse.ArgumentTypeError("tohost address must fit in 32 bits")
    return address


def resolve_executable(value: str) -> str:
    executable = shutil.which(value)
    if executable is None:
        raise FileNotFoundError(f"Required executable not found or not executable: {value}")
    return executable


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", default="../build/rv32imc_zicsr/rvx_simulator")
    parser.add_argument("--objcopy", default="riscv32-unknown-elf-objcopy")
    parser.add_argument("--elf-dir", type=Path, required=True, help="ACT4 output directory containing test ELFs")
    parser.add_argument("--elf-manifest", type=Path, help="file listing selected ELF paths relative to --elf-dir")
    parser.add_argument("--output-dir", type=Path, default=Path("test_output"))
    parser.add_argument("--max-cycles", type=int, default=500000)
    parser.add_argument("--tohost-address", type=parse_address, default=0x200FF0)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        simulator = resolve_executable(args.simulator)
        objcopy = resolve_executable(args.objcopy)
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    if not args.elf_dir.is_dir():
        print(f"ERROR: ACT4 ELF directory not found: {args.elf_dir}", file=sys.stderr)
        return 2

    if args.elf_manifest:
        try:
            paths = [Path(line) for line in args.elf_manifest.read_text().splitlines() if line]
        except OSError as exc:
            print(f"ERROR: cannot read ELF manifest: {exc}", file=sys.stderr)
            return 2
        if any(path.is_absolute() or ".." in path.parts or path.suffix != ".elf" for path in paths):
            print(f"ERROR: invalid path in ELF manifest: {args.elf_manifest}", file=sys.stderr)
            return 2
        elf_files = [args.elf_dir / path for path in paths]
        missing = [path for path in elf_files if not path.is_file()]
        if missing:
            print(f"ERROR: selected ELF not found: {missing[0]}", file=sys.stderr)
            return 2
    else:
        elf_files = sorted(args.elf_dir.rglob("*.elf"))
    if not elf_files:
        print(f"ERROR: no ACT4 test ELFs found in {args.elf_dir}", file=sys.stderr)
        return 1

    args.output_dir.mkdir(parents=True, exist_ok=True)
    passed_count = 0
    failed_count = 0

    print(f"Running {len(elf_files)} RISC-V Tests on RVX Simulator...\n")
    for elf_file in elf_files:
        relative_path = elf_file.relative_to(args.elf_dir)
        test_name = relative_path.with_suffix("")
        memory_file = args.output_dir / "images" / relative_path.with_suffix(".mem")
        log_file = args.output_dir / "logs" / relative_path.with_suffix(".log")
        memory_file.parent.mkdir(parents=True, exist_ok=True)
        log_file.parent.mkdir(parents=True, exist_ok=True)

        with log_file.open("w", encoding="utf-8") as log:
            try:
                conversion = subprocess.run(
                    [objcopy, "-O", "verilog", "--verilog-data-width=4", str(elf_file), str(memory_file)],
                    stdout=log,
                    stderr=subprocess.STDOUT,
                    check=False,
                )
                if conversion.returncode != 0:
                    failed_count += 1
                    print(f"FAILED {test_name} (objcopy exited with {conversion.returncode}; see {log_file})")
                    continue

                simulation = subprocess.run(
                    [
                        simulator,
                        str(memory_file),
                        f"--max-cycles={args.max_cycles}",
                        f"--tohost-address={args.tohost_address:#x}",
                    ],
                    stdout=log,
                    stderr=subprocess.STDOUT,
                    check=False,
                )
            except OSError as exc:
                failed_count += 1
                print(f"FAILED {test_name} ({exc}; see {log_file})")
                continue

        if simulation.returncode == 0:
            passed_count += 1
            print(f"PASSED {test_name}")
        else:
            failed_count += 1
            print(f"FAILED {test_name} (simulator exited with {simulation.returncode}; see {log_file})")

    print(f"\nTotals:\n\n  Passed: {passed_count}\n  Failed: {failed_count}")
    if failed_count:
        return 1
    print("\nRVX Processor Core passed all selected RISC-V tests.\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
