#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/versions.env"

mkdir -p "$ACT_DIR"
curl --fail --silent --show-error --location --retry 3 \
  "https://codeload.github.com/riscv/riscv-arch-test/tar.gz/${ACT4_REVISION}" |
  tar -xz --strip-components=1 -C "$ACT_DIR" \
    --exclude='*/tests-dev' --exclude='*/tests/rv64e' --exclude='*/tests/rv64i'

cd "$ACT_DIR"
uv --no-cache python install "$ACT4_PYTHON_VERSION"
uv sync --locked --no-dev --no-cache --python "$ACT4_PYTHON_VERSION"
