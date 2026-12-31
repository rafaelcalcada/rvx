#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/versions.env"

export HOME="${HOME:-/home/rvx}"

python3 -m venv "$HOME/.venv"
"$HOME/.venv/bin/python" -m pip install --no-cache-dir --only-binary=:all: \
  "$JINJA2_REQUIREMENT" "$MARKDOWN_REQUIREMENT" "$ZENSICAL_REQUIREMENT"
