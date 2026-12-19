#!/usr/bin/env python3
"""Build and run CoreMark across RVX ISA configurations.

Quick runs check for regressions against a reference; full runs produce
reportable results without a reference comparison.
"""

import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys
from decimal import Decimal
from pathlib import Path


ROOT = Path(__file__).resolve().parent
BUILD = ROOT / "build"
REPOSITORY = ROOT.parent.parent
SIMULATOR = REPOSITORY / "simulator"
REFERENCE = ROOT / "reference.json"
ITERATIONS = {"quick": 10, "full": 1000}
DURATION_ERROR = "ERROR! Must execute for at least 10 secs for a valid result!"
# Seed, list, matrix, and state CRCs for the upstream 2K data sets.
EXPECTED_CRCS = {
    "performance": ("0xe9f5", "0xe714", "0x1fd7", "0x8e3a"),
    "validation": ("0x18f2", "0xe3c1", "0x0747", "0x8d84"),
}
# Architecture and simulator extension switches: E, C, M, Zmmul.
CONFIGURATIONS = (
    ("rv32e_zicsr", True, False, False, False),
    ("rv32ec_zicsr", True, True, False, False),
    ("rv32em_zicsr", True, False, True, False),
    ("rv32e_zicsr_zmmul", True, False, False, True),
    ("rv32ec_zicsr_zmmul", True, True, False, True),
    ("rv32emc_zicsr", True, True, True, False),
    ("rv32i_zicsr", False, False, False, False),
    ("rv32ic_zicsr", False, True, False, False),
    ("rv32i_zicsr_zmmul", False, False, False, True),
    ("rv32ic_zicsr_zmmul", False, True, False, True),
    ("rv32im_zicsr", False, False, True, False),
    ("rv32imc_zicsr", False, True, True, False),
)


def run_command(command, log):
    """Run a build or simulator command, capturing its output in log."""
    with log.open("w", encoding="utf-8") as output:
        result = subprocess.run(command, stdout=output, stderr=subprocess.STDOUT, check=False)
    if result.returncode:
        raise RuntimeError(f"Command failed ({result.returncode}): {' '.join(map(str, command))}\nSee {log}")


def read_result(log, run_type, mode):
    """Validate a seed run and return its ticks and score.

    Quick runs may be too short for CoreMark's reporting requirement. Accept
    that duration error only, while still checking the seed and algorithm CRCs.
    """
    output = log.read_text(encoding="utf-8")
    ticks = re.search(r"^Total ticks\s*:\s*(\d+)\s*$", output, re.MULTILINE)
    score = re.search(r"^CoreMark/MHz\s*:\s*(\d+\.\d{2})\s*$", output, re.MULTILINE)
    iterations = re.search(r"^Iterations\s*:\s*(\d+)\s*$", output, re.MULTILINE)
    crc_names = ("seedcrc", r"\[0\]crclist", r"\[0\]crcmatrix", r"\[0\]crcstate")
    crcs = [
        re.search(rf"^{name}[ \t]*:[ \t]*(0x[0-9a-f]+)[ \t]*$", output, re.MULTILINE)
        for name in crc_names
    ]
    # Ten simulated seconds at the firmware's 12 MHz timer frequency.
    short_run = mode == "quick" and ticks and int(ticks.group(1)) < 120_000_000
    expected_error = short_run and output.count(DURATION_ERROR) == 1
    remaining_output = output.replace(DURATION_ERROR, "", 1) if expected_error else output
    if (
        not ticks
        or int(ticks.group(1)) <= 0
        or not score
        or not iterations
        or int(iterations.group(1)) != ITERATIONS[mode]
        or any(not crc or crc.group(1) != expected for crc, expected in zip(crcs, EXPECTED_CRCS[run_type]))
        or re.search(r"\bERROR[!:]", remaining_output)
        or (short_run and (not expected_error or "Errors detected" not in output))
        or (not short_run and ("Correct operation validated." not in output or "Errors detected" in output))
        or (mode == "full" and int(ticks.group(1)) < 120_000_000)
    ):
        raise RuntimeError(f"Invalid {run_type} result; see {log}")
    return int(ticks.group(1)), score.group(1)


def run_configuration(config, mode):
    """Build matching firmware and simulator, then run both seed sets.

    Return the architecture and performance run's ticks and CoreMark/MHz;
    the validation run is checked but does not contribute to the score.
    """
    arch, enable_e, enable_c, enable_m, enable_zmmul = config
    directory = BUILD / mode / arch
    firmware = directory / "firmware"
    simulator = directory / "simulator"
    directory.mkdir(parents=True, exist_ok=True)

    configure = [
        "cmake", "-S", str(ROOT), "-B", str(firmware),
        f"-DRVX_ARCH={arch}", "-DCMAKE_BUILD_TYPE=Release",
        f"-DCOREMARK_ITERATIONS={ITERATIONS[mode]}",
    ]
    # CMake only needs the toolchain argument when creating the build tree.
    if not (firmware / "CMakeCache.txt").exists():
        configure.extend(["--toolchain", str(REPOSITORY / "sdk" / "RVXToolchain.cmake")])
    run_command(configure, directory / "firmware-configure.log")
    run_command(["cmake", "--build", str(firmware), "--parallel", "2"], directory / "firmware-build.log")

    run_command(
        [
            "cmake", "-S", str(SIMULATOR), "-B", str(simulator),
            "-DCMAKE_BUILD_TYPE=Release",
            f"-DENABLE_E={'ON' if enable_e else 'OFF'}",
            f"-DENABLE_C={'ON' if enable_c else 'OFF'}",
            f"-DENABLE_M={'ON' if enable_m else 'OFF'}",
            f"-DENABLE_ZMMUL={'ON' if enable_zmmul else 'OFF'}",
        ],
        directory / "simulator-configure.log",
    )
    run_command(["cmake", "--build", str(simulator), "--parallel", "2"], directory / "simulator-build.log")

    results = {}
    for run_type in ("performance", "validation"):
        log = directory / f"{run_type}.log"
        run_command(
            [
                str(simulator / "rvx_simulator"),
                str(firmware / f"rvx_coremark_{run_type}.mem"),
                "--tohost-address", "0x200ff0",
                "--max-cycles", "2000000000",
            ],
            log,
        )
        results[run_type] = read_result(log, run_type, mode)
    return arch, results["performance"][0], results["performance"][1]


def read_reference():
    """Load and validate reference ticks and two-decimal scores for every ISA."""
    reference = json.loads(REFERENCE.read_text(encoding="utf-8"))
    architectures = {config[0] for config in CONFIGURATIONS}
    if (
        not isinstance(reference, dict)
        or set(reference) != architectures
        or any(
            not isinstance(result, dict)
            or set(result) != {"ticks", "coremark_per_mhz"}
            or type(result["ticks"]) is not int
            or result["ticks"] <= 0
            or not isinstance(result["coremark_per_mhz"], str)
            or re.fullmatch(r"\d+\.\d{2}", result["coremark_per_mhz"]) is None
            for result in reference.values()
        )
    ):
        raise RuntimeError(f"Invalid CoreMark reference; see {REFERENCE}")
    return reference


def compare_reference(results, reference):
    """Reject higher tick counts or lower scores, reporting both metrics."""
    differences = [
        f"{arch}: ticks {reference[arch]['ticks']} -> {ticks}, "
        f"CoreMark/MHz {reference[arch]['coremark_per_mhz']} -> {score}"
        for arch, ticks, score in results
        if ticks > reference[arch]["ticks"]
        or Decimal(score) < Decimal(reference[arch]["coremark_per_mhz"])
    ]
    if differences:
        raise RuntimeError("RVX performance regressed!\n\n" + "\n".join(differences))


def main():
    """Run the selected mode and print results or a failure diagnostic."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=ITERATIONS)
    parser.add_argument("--record-reference", action="store_true", help="record quick performance results as the reference")
    args = parser.parse_args()
    if args.record_reference and args.mode != "quick":
        parser.error("--record-reference requires quick mode")

    try:
        print("\nRunning CoreMark benchmarks...\n", file=sys.stderr, flush=True)
        reference = read_reference() if args.mode == "quick" and not args.record_reference else None
        # Configurations are independent; each runs its two seed sets in order.
        with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count() or 1) as executor:
            results = list(executor.map(lambda config: run_configuration(config, args.mode), CONFIGURATIONS))
        if args.record_reference:
            REFERENCE.write_text(
                json.dumps(
                    {arch: {"ticks": ticks, "coremark_per_mhz": score} for arch, ticks, score in results}, indent=2
                )
                + "\n",
                encoding="utf-8",
            )
        elif reference is not None:
            compare_reference(results, reference)
    except (OSError, RuntimeError, json.JSONDecodeError) as error:
        print(f"CoreMark benchmark failed: {error}", file=sys.stderr)
        return 1

    print(f"\n{'RVX ISA':<22} {'Performance ticks':>17} {'CoreMark/MHz':>12} {'Validation':>10}")
    print(f"{'-' * 22} {'-' * 17} {'-' * 12} {'-' * 10}")
    for arch, ticks, score in results:
        print(f"{arch:<22} {ticks:>17} {score:>12} {'PASS':>10}")
    if args.mode == "quick":
        print("\nQuick results are not valid for CoreMark reporting.")
        if args.record_reference:
            print(f"Reference saved to {REFERENCE}")
    print(f"\nFull build and run logs: {BUILD / args.mode}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
