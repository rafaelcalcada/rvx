#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

"""Build ACT RV32E tests with the RVX UDB overlay."""

import os
import sys
from pathlib import Path

import riscv_udb
from act.build import build
from act.build_plan import generate_build_plan
from act.config import CoverageSimulator, load_config
from act.parse_test_constraints import generate_test_dict
from act.parse_udb_config import get_config_params
from act.select_tests import select_tests, write_test_list
from riscv_udb.generators import generate_config_header


def main() -> int:
    config_path, overlay, workdir_arg, jobs_arg, manifest = sys.argv[1:]
    config = load_config(Path(config_path))
    workdir = Path(workdir_arg).absolute()
    jobs = int(jobs_arg) or (os.cpu_count() or 1)

    arch = riscv_udb.Database.bundled(overlays=[overlay]).configure(config.udb_config)
    env_dir = workdir / config.name / "env"
    env_dir.mkdir(parents=True, exist_ok=True)
    for language, extension in (("c", "h"), ("sv", "svh")):
        path = env_dir / f"rvtest_config.{extension}"
        contents = generate_config_header(arch, language)
        if not path.exists() or path.read_text() != contents:
            path.write_text(contents)
    extensions = frozenset(ext.name for ext in arch.possible_extensions)
    (env_dir / "extensions.txt").write_text("".join(f"{ext}\n" for ext in sorted(extensions)))

    tests_dir = Path("tests").absolute()
    params = get_config_params(config.udb_config)
    if params["MXLEN"] != 32:
        raise ValueError("RV32E tests require MXLEN=32")
    selected = select_tests(
        generate_test_dict(tests_dir, "E,Zmmul"),
        extensions,
        params,
        harts=config.harts,
        include_priv_tests=config.include_priv_tests,
    )
    if not any(Path(name).parts[:2] == ("rv32e", "E") for name in selected):
        raise RuntimeError("ACT did not select any RV32E E-extension tests")
    if any(Path(name).parts[0] != "rv32e" for name in selected):
        raise RuntimeError("ACT selected a test outside the RV32E suite")
    write_test_list(config.name, selected, workdir / config.name / "test_list.md")
    print(f"Selected {len(selected)} ACT tests for {config.name}", flush=True)

    tasks = generate_build_plan(
        config, 32, selected, tests_dir, Path("coverpoints").absolute(), workdir,
        coverage_enabled=False, coverage_simulator=CoverageSimulator.QUESTA, jobs=jobs,
    )
    result = build(tasks, jobs=jobs, cache_root=workdir)
    print(f"ACT build: {result.succeeded} succeeded, {result.skipped} up-to-date, {result.failed} failed")
    if result.errors:
        return 1
    Path(manifest).write_text("".join(f"{Path(name).with_suffix('.elf')}\n" for name in sorted(selected)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
