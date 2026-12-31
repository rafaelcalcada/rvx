#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/versions.env"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  bash-completion build-essential ca-certificates ccache clang-format cmake curl \
  device-tree-compiler gdb git liblz4-dev locales ninja-build openssh-client perl \
  python3 python3-venv sudo "tig=${TIG_VERSION}" unzip \
  "universal-ctags=${CTAGS_VERSION}" vim zlib1g-dev
apt-get clean
rm -rf /var/lib/apt/lists/*
ln -s /usr/bin/ctags-universal /usr/local/bin/ctags

locale-gen en_US.UTF-8
update-locale LANG=en_US.UTF-8

if id -u ubuntu >/dev/null 2>&1; then
  userdel -r ubuntu
fi
groupadd -g 1000 rvx
useradd -m -u 1000 -g rvx -s /bin/bash rvx
printf '%s\n' 'rvx ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/rvx
chmod 0440 /etc/sudoers.d/rvx
cat >> /home/rvx/.bashrc <<'EOF'
source /usr/lib/git-core/git-sh-prompt
PROMPT_COMMAND='__git_ps1 "\[\033[01;32m\]\u@\h \[\033[01;34m\]\w \[\033[01;33m\]" "\[\033[00m\] \$ " "(%s)"'
EOF
