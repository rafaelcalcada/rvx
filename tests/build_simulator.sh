#!/bin/sh
# SPDX-License-Identifier: MIT

# Usage: sh tests/build_simulator.sh <architecture>
# Build one simulator in tests/build/<architecture>/ for reuse by test suites.
set -eu

cd "$(dirname "$0")"
arch=$1
build="build/$arch"
mkdir -p "$build"

# Hold an exclusive per-architecture lock until this script exits, so parallel
# suites cannot build the same configuration concurrently. Check for an existing
# executable after locking: another process may have built it while we waited.
exec 9>"$build/.lock"
flock 9

# Reuse the executable without checking for source changes. To force a rebuild,
# remove the build directory when no builds for this architecture are running.
if [ -x "$build/rvx_simulator" ]; then
    exit 0
fi

# The base ISA before the first underscore encodes E, C and M; Zmmul is a
# separate underscore-delimited extension (for example, rv32ec_zicsr_zmmul).
base=${arch%%_*}
enabled() {
    case "$1" in
        *"$2"*) echo ON ;;
        *) echo OFF ;;
    esac
}

cmake -S ../simulator -B "$build" -DCMAKE_BUILD_TYPE=Release \
    -DENABLE_E="$(enabled "$base" e)" -DENABLE_C="$(enabled "$base" c)" \
    -DENABLE_M="$(enabled "$base" m)" -DENABLE_ZMMUL="$(enabled "$arch" _zmmul)"
cmake --build "$build" --parallel 2
