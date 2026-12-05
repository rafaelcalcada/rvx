#!/usr/bin/env python3
"""Prepare portable ACT config paths for UDB's absolute overlay requirement."""

import hashlib
import json
import sys
from pathlib import Path


def write_if_changed(path: Path, contents: str) -> None:
    if not path.exists() or path.read_text() != contents:
        path.write_text(contents)


def replace_once(contents: str, old: str, new: str) -> str:
    if contents.count(old) != 1:
        raise ValueError(f"Expected exactly one occurrence of {old!r} in ACT config")
    return contents.replace(old, new)


source = Path(__file__).resolve().parent
output = Path(sys.argv[1]).resolve()
output.mkdir(parents=True, exist_ok=True)

udb_config = replace_once(
    (source / "rvx-rv32e.yaml").read_text(),
    '"@RV32E_OVERLAY@"', json.dumps(str(source / "arch_overlay"))
)
overlay_hash = hashlib.sha256((source / "arch_overlay" / "ext" / "E.yaml").read_bytes()).hexdigest()
udb_config += f"\n# Overlay SHA-256: {overlay_hash}\n"
write_if_changed(output / "rvx-rv32e.yaml", udb_config)

test_config = (source / "test_config.yaml").read_text()
for key, value in {
    "udb_config": output / "rvx-rv32e.yaml",
    "linker_script": source.parent / "link.ld",
    "dut_include_dir": source,
}.items():
    line = next(line for line in test_config.splitlines() if line.startswith(f"{key}:"))
    test_config = replace_once(test_config, line, f"{key}: {json.dumps(str(value))}")
write_if_changed(output / "test_config.yaml", test_config)
