# Base image
FROM ubuntu:24.04

ARG TARGETARCH

RUN case "${TARGETARCH}" in \
  amd64|arm64) ;; \
  *) echo "Unsupported target architecture: ${TARGETARCH}" >&2; exit 1 ;; \
  esac

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8
ENV PATH="/home/rvx/.local/bin:${PATH}"

# 1. Install all necessary packages in a single step
RUN apt-get update && apt-get install -y --ignore-missing \
  sudo build-essential curl git python3 python3-pip python3-venv vim cmake ninja-build \
  flex bison gdb bash-completion clang-format ccache ssh help2man perl make autoconf g++ \
  libgoogle-perftools-dev numactl perl-doc libfl2 libfl-dev zlib1g-dev automake autotools-dev \
  python3-tomli libmpc-dev libmpfr-dev libgmp-dev gawk texinfo gperf libtool patchutils bc \
  libexpat-dev libglib2.0-dev libslirp-dev locales unzip gnupg device-tree-compiler \
  libboost-regex-dev libboost-system-dev && locale-gen en_US.UTF-8 && \
  update-locale LANG=en_US.UTF-8 && apt-get clean && rm -rf /var/lib/apt/lists/*

# 2. Create the RVX user
RUN if id -u ubuntu 2>/dev/null; then \
  userdel -r ubuntu || true; \
  fi && \
  groupadd -g 1000 rvx && useradd -m -g 1000 -s /bin/bash rvx && \
  echo "rvx ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# 3. Install Verilator
RUN git clone https://github.com/verilator/verilator.git /tmp/verilator && \
  cd /tmp/verilator && git checkout stable && autoconf && \
  ./configure && make -j$(nproc) && make install && \
  rm -rf /tmp/verilator

# 4. Install Verible
RUN set -eux; \
  case "${TARGETARCH}" in \
  amd64) verible_arch=x86_64 ;; \
  arm64) verible_arch=arm64 ;; \
  esac; \
  verible_version=v0.0-4318-g18044dc8; \
  curl -fsSL "https://github.com/chipsalliance/verible/releases/download/${verible_version}/verible-${verible_version}-linux-static-${verible_arch}.tar.gz" -o /tmp/verible.tar.gz; \
  tar -xzf /tmp/verible.tar.gz -C /tmp; \
  cp "/tmp/verible-${verible_version}/bin/"* /usr/local/bin/; \
  rm -rf "/tmp/verible-${verible_version}" /tmp/verible.tar.gz; \
  verible-verilog-format --version

# 5. Install the RISC-V GNU Toolchain
RUN git clone https://github.com/riscv/riscv-gnu-toolchain /tmp/riscv-gnu-toolchain && \
  cd /tmp/riscv-gnu-toolchain && \
  ./configure --with-arch=rv32i --with-abi=ilp32 --prefix=/usr/local \
  --with-multilib-generator="rv32i-ilp32--;rv32e-ilp32e--" && \
  make && make install && \
  rm -rf /tmp/riscv-gnu-toolchain

# Confirm the RV32E multilib was built alongside the default RV32I libraries.
RUN riscv32-unknown-elf-gcc --print-multi-lib | grep -q 'ilp32e'

# ACT4 requires GCC 15 or newer.
RUN version="$(riscv32-unknown-elf-gcc -dumpversion)" && \
  major="$(printf '%s\n' "$version" | cut -d. -f1)" && \
  test "$major" -ge 15

# 6. Install Universal Ctags
RUN git clone https://github.com/universal-ctags/ctags.git /tmp/ctags && \
  cd /tmp/ctags && ./autogen.sh && ./configure && make -j$(nproc) && make install && \
  rm -rf /tmp/ctags

# 7. Customize bash prompt
RUN echo "PS1='\[\033[01;32m\]\u@\h \[\033[01;34m\]\w\[\033[01;33m\]\$(__git_ps1 \" (%s)\")\[\033[00m\] \$ '" >> /home/rvx/.bashrc

# 8. Install the RISC-V Sail reference model used by ACT4 signature generation
ARG SAIL_VERSION=0.17.1
RUN set -eux; \
  archive="sail-riscv-$(uname)-$(arch).tar.gz"; \
  curl -fsSL "https://github.com/riscv/sail-riscv/releases/download/${SAIL_VERSION}/${archive}" \
  -o /tmp/sail-riscv.tar.gz; \
  tar -xzf /tmp/sail-riscv.tar.gz --strip-components=1 -C /usr/local; \
  rm /tmp/sail-riscv.tar.gz; \
  sail_riscv_sim --version

# 9. Install Tig
RUN apt-get update && apt-get install -y --no-install-recommends libncursesw5-dev && \
  apt-get clean && rm -rf /var/lib/apt/lists/* && \
  curl -fsSL https://github.com/jonas/tig/releases/download/tig-2.5.4/tig-2.5.4.tar.gz | tar -xz -C /tmp && \
  cd /tmp/tig-2.5.4 && make prefix=/usr/local && make install prefix=/usr/local && \
  rm -rf /tmp/tig-2.5.4

# 10. Install LZ4 development files for Verilator FST support
RUN apt-get update && apt-get install -y --no-install-recommends liblz4-dev && \
  apt-get clean && rm -rf /var/lib/apt/lists/*

USER rvx
WORKDIR /home/rvx

# 11. Clone ACT4 and install its pinned Python and Ruby dependencies
ENV ACT_DIR="/home/rvx/riscv-arch-test" \
  BUNDLE_PATH="/home/rvx/.local/share/gem/bundle" \
  MISE_YES=1
RUN git clone --depth 1 --branch act4 https://github.com/riscv/riscv-arch-test.git "$ACT_DIR" && \
  curl -fsSL https://mise.jdx.dev/install.sh | sh && \
  cd "$ACT_DIR" && mise install && mise deps --skip prek

# 12. Create a default Python virtual environment with Zensical
RUN python3 -m venv /home/rvx/.venv && \
  /home/rvx/.venv/bin/pip install --no-cache-dir --upgrade pip && \
  /home/rvx/.venv/bin/pip install --no-cache-dir zensical

ENV PATH="/home/rvx/.venv/bin:/home/rvx/.local/bin:${PATH}"

# 13. Add bash aliases
RUN echo "alias ll='ls -la'" >> /home/rvx/.bash_aliases && \
  echo "alias ..='cd ..'" >> /home/rvx/.bash_aliases && \
  echo "alias e='exit 0'" >> /home/rvx/.bash_aliases

CMD ["bash"]
