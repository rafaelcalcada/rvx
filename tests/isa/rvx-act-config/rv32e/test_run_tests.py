#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

"""Tests for selecting ACT ELFs to run."""

import contextlib
import io
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import run_tests


class ElfManifestTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.elf_dir = self.root / "elfs"
        self.elf_dir.mkdir()
        self.manifest = self.root / "elfs.txt"
        self.args = [
            "--simulator", sys.executable,
            "--objcopy", sys.executable,
            "--elf-dir", str(self.elf_dir),
            "--elf-manifest", str(self.manifest),
            "--output-dir", str(self.root / "output"),
        ]

    def run_with_output(self) -> tuple[int, str]:
        output = io.StringIO()
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            result = run_tests.main(self.args)
        return result, output.getvalue()

    def test_runs_only_manifest_entries(self) -> None:
        (self.elf_dir / "selected.elf").touch()
        (self.elf_dir / "stale.elf").touch()
        self.manifest.write_text("selected.elf\n")
        with patch("run_tests.subprocess.run", return_value=subprocess.CompletedProcess([], 0)) as run:
            result, output = self.run_with_output()
        self.assertEqual(result, 0)
        self.assertIn("PASSED selected", output)
        self.assertNotIn("stale", output)
        self.assertEqual(run.call_count, 2)

    def test_rejects_missing_selected_elf(self) -> None:
        self.manifest.write_text("missing.elf\n")
        result, output = self.run_with_output()
        self.assertEqual(result, 2)
        self.assertIn("selected ELF not found", output)

    def test_rejects_paths_outside_elf_directory(self) -> None:
        self.manifest.write_text("../outside.elf\n")
        result, output = self.run_with_output()
        self.assertEqual(result, 2)
        self.assertIn("invalid path in ELF manifest", output)


if __name__ == "__main__":
    unittest.main()
