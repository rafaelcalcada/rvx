#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/versions.env"

target_arch=${1:?Target architecture is required}
case "$target_arch" in
  amd64)
    linux_arch=x86_64
    verible_arch=x86_64
    xpack_arch=x64
    ubuntu_archive=https://archive.ubuntu.com/ubuntu
    ;;
  arm64)
    linux_arch=aarch64
    verible_arch=arm64
    xpack_arch=arm64
    ubuntu_archive=https://ports.ubuntu.com/ubuntu-ports
    ;;
  *)
    printf 'Unsupported target architecture: %s\n' "$target_arch" >&2
    exit 1
    ;;
esac

download() {
  curl --fail --silent --show-error --location --retry 3 "$@"
}

verilator_deb=$(mktemp)
trap 'rm -f -- "$verilator_deb"' EXIT
download "${ubuntu_archive}/pool/universe/v/verilator/verilator_${VERILATOR_VERSION}_${target_arch}.deb" \
  -o "$verilator_deb"
dpkg-deb -x "$verilator_deb" /
verilator --version

download "https://github.com/chipsalliance/verible/releases/download/${VERIBLE_VERSION}/verible-${VERIBLE_VERSION}-linux-static-${verible_arch}.tar.gz" |
  tar -xz --strip-components=2 -C /usr/local/bin --wildcards "verible-${VERIBLE_VERSION}/bin/*"
verible-verilog-format --version

mkdir -p /opt/riscv
download "https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download/v${RISCV_GCC_VERSION}/xpack-riscv-none-elf-gcc-${RISCV_GCC_VERSION}-linux-${xpack_arch}.tar.gz" |
  tar -xz --strip-components=1 -C /opt/riscv \
    --exclude='*/riscv-none-elf/lib/rv64*' --exclude='*/lib/gcc/riscv-none-elf/*/rv64*' \
    --exclude='*/riscv-none-elf-gfortran' --exclude='*/f951' \
    --exclude='*/finclude' --exclude='*/libgfortran*' --exclude='*/libcaf_single.a'
for tool in /opt/riscv/bin/riscv-none-elf-*; do
  ln -s "$tool" "/usr/local/bin/riscv32-unknown-elf-${tool##*/riscv-none-elf-}"
done

gcc_version=$(riscv32-unknown-elf-gcc -dumpversion)
if (( ${gcc_version%%.*} < 15 )); then
  printf 'ACT4 requires GCC 15 or newer; found %s\n' "$gcc_version" >&2
  exit 1
fi
multilibs=$(riscv32-unknown-elf-gcc --print-multi-lib)
if ! grep -qF '@march=rv32i@mabi=ilp32' <<< "$multilibs" ||
   ! grep -qF '@march=rv32e@mabi=ilp32e' <<< "$multilibs"; then
  printf 'The RISC-V GCC package must provide both RV32I and RV32E multilibs.\n' >&2
  exit 1
fi

download "https://github.com/riscv/sail-riscv/releases/download/${SAIL_VERSION}/sail-riscv-Linux-${linux_arch}.tar.gz" |
  tar -xz --strip-components=1 -C /usr/local
sail_riscv_sim --version

uv_platform="${linux_arch}-unknown-linux-gnu"
download "https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/uv-${uv_platform}.tar.gz" |
  tar -xz --strip-components=1 -C /usr/local/bin "uv-${uv_platform}/uv"
uv --version
